# tfmodule-aws-alb 예제

[tfmodule-aws-alb](https://github.com/oniops/tfmodule-aws-alb) `v1.3.0` 모듈로 Application Load Balancer(ALB)를 만드는 예제 모음입니다.
모든 예제는 [tfmodule-context](https://github.com/oniops/tfmodule-context) `v1.3.6` 으로 공통 context(프로젝트·리전·환경·태그 정보)를 만들고, 이를 ALB 모듈에 넘깁니다.

## 예제 목록

| 예제 | 리스너 | 내용 |
|------|--------|------|
| [simple](./simple) | 없음 | 리스너 없이 퍼블릭 서브넷에 ALB 만 생성 |
| [alb-http](./alb-http) | HTTP 80, HTTP 8080 | 80 → 443 리다이렉트(`HTTP_301`), 8080 고정 응답(`200 Fixed message`) |
| [alb-https](./alb-https) | HTTP 80, HTTPS 443 | 80 → 443 리다이렉트, 443 은 ACM 인증서로 TLS 종료 후 고정 응답(`503 Service Unavailable`) |

세 예제 모두 같은 VPC·서브넷을 조회하고, 같은 보안 그룹(`allow_tls`)을 만들어 ALB 에 연결합니다. 차이는 `module "alb"` 의 리스너 설정뿐입니다.

## 공통 구성

### context

`main.tf` 의 `module "ctx"` 에 context 값을 직접 적습니다. 별도 `terraform.tfvars` 나 입력 변수는 없습니다.

```hcl
module "ctx" {
  source = "git::https://github.com/oniops/tfmodule-context.git?ref=v1.3.6"
  context = {
    project     = "ngrinder"
    region      = "ap-northeast-2"
    environment = "Testbed"
    customer    = "flytotheskey"
    department  = "DevOps"
    owner       = "master.ops@example.com"
    domain      = "example.com"
    pri_domain  = "exam.internal"
  }
  team        = "DevOps"
  cost_center = "20211129"
}
```

- `team`, `cost_center` 는 `context` 객체가 아니라 `module "ctx"` 의 별도 인자입니다. `context` 안에 넣으면 오류 없이 무시되어 `Team`, `CostCenter` 태그가 붙지 않습니다.
- 이 값으로 만들어지는 이름 접두어(`name_prefix`)는 `ngrinder-an2t` 입니다 (`{project}-{리전 약어}{환경 첫 글자}`).
- 리소스 태그: `Project`, `Environment`, `Department`, `Owner`, `Customer`, `ManagedBy`, `Team`, `CostCenter`

### 조회하는 기존 리소스 (`data.tf`)

예제는 VPC 와 서브넷을 새로 만들지 않고, `name_prefix` 규칙으로 이름 붙은 기존 리소스를 찾습니다.

| 대상 | 조회 조건 | 위 context 기준 값 |
|------|-----------|--------------------|
| VPC | `tag:Name = {name_prefix}-vpc` | `ngrinder-an2t-vpc` |
| 퍼블릭 서브넷 | 위 VPC 안에서 `tag:Name = {name_prefix}-pub*` | `ngrinder-an2t-pub*` |
| ACM 인증서 (`alb-https` 만) | `domain = "*.opsnow.kr"` | |

조회 결과가 없으면 `plan` 단계에서 실패합니다. 다른 VPC 를 쓰려면 `module "ctx"` 의 `project`·`environment`·`region` 을 그 VPC 이름에 맞게 바꾸거나 `data.tf` 의 필터를 수정하세요.

### 생성되는 리소스

| 리소스 | 이름 | 설명 |
|--------|------|------|
| `aws_security_group.this` | `allow_tls` | VPC CIDR 에서 들어오는 TCP 80·443 허용, 아웃바운드 전체 허용 |
| `module.alb` → `aws_lb` | `ngrinder-an2t-pub-alb` | `{name_prefix}-{name}-alb`, `name = "pub"`, internet-facing (`internal = false`), IPv4 |
| `module.alb` → `aws_lb_listener` | | `alb-http` 2개, `alb-https` 2개, `simple` 없음 |

### 출력값 (`outputs.tf`)

| 출력 | 내용 |
|------|------|
| `context` | `module.ctx.context` 전체 |
| `pub_subnet_ids` | ALB 를 배치한 퍼블릭 서브넷 ID 목록 |

## 사전 준비

- Terraform `>= 1.7.0` (`terraform test` 의 `mock_provider` 사용. 배포만 할 때는 `providers.tf` 기준 `>= 1.5.7`)
- AWS provider `hashicorp/aws >= 6.0`
- ALB, 보안 그룹, 리스너를 만들 수 있는 AWS 자격 증명
- `ap-northeast-2` 에 `ngrinder-an2t-vpc` VPC 와 `ngrinder-an2t-pub*` 퍼블릭 서브넷 (서로 다른 AZ 에 2개 이상)
- `alb-https`: 같은 리전에 `*.opsnow.kr` ACM 인증서 (발급 완료 상태)
- 모듈 태그 `v1.3.0` 이 `oniops/tfmodule-aws-alb` 에 있어야 `terraform init` 이 성공합니다.

## 배포

AWS provider 는 `AWS_PROFILE` 등 환경 변수의 자격 증명을 사용하고, 리전은 context 값(`ap-northeast-2`)에서 가져옵니다.

```bash
cd tfmodule-aws-alb/alb-http
export AWS_PROFILE=<profile>

terraform init
terraform plan
terraform apply
```

## 확인

```bash
ALB_NAME=ngrinder-an2t-pub-alb

aws elbv2 describe-load-balancers --names $ALB_NAME \
  --query 'LoadBalancers[0].[DNSName,Scheme,State.Code]' --output text

LB_ARN=$(aws elbv2 describe-load-balancers --names $ALB_NAME --query 'LoadBalancers[0].LoadBalancerArn' --output text)
aws elbv2 describe-listeners --load-balancer-arn $LB_ARN \
  --query 'Listeners[].[Port,Protocol,DefaultActions[0].Type]' --output table
```

보안 그룹이 VPC CIDR 에서 오는 트래픽만 허용하므로, 응답 확인은 같은 VPC 안의 인스턴스에서 합니다.

```bash
DNS=<위에서 확인한 DNSName>
curl -I http://$DNS/          # alb-http, alb-https: 301 → https://...:443
curl -k https://$DNS/         # alb-https: 503 Service Unavailable
```

## 테스트

각 예제의 `tests/*.tftest.hcl` 은 mock provider 로 `plan` 만 수행합니다. AWS 자격 증명이나 실제 VPC 없이 실행됩니다 (모듈 다운로드를 위한 GitHub 접근은 필요).

```bash
cd tfmodule-aws-alb/simple
terraform init
terraform test
```

| 예제 | 검증 내용 |
|------|-----------|
| `simple` | ALB 이름 규칙, mock 서브넷 2개 사용, 리스너 0개 |
| `alb-http` | ALB 이름 규칙, HTTP 리스너 2개, HTTPS 리스너 0개 |
| `alb-https` | ALB 이름 규칙, HTTP 리스너 1개, HTTPS 리스너 1개 |

## 삭제

```bash
terraform destroy
```

`enable_deletion_protection` 기본값이 `false` 라 바로 삭제됩니다.

## 주의사항

- **동시 배포 불가**: 세 예제의 ALB 이름(`ngrinder-an2t-pub-alb`)과 보안 그룹 이름(`allow_tls`)이 같습니다. 한 번에 하나만 배포하거나, `module "alb"` 의 `name` 과 `sg.tf` 의 `name` 을 바꾸세요.
- **외부 접근 차단**: ALB 는 internet-facing 이지만 보안 그룹이 VPC CIDR 만 허용합니다. 인터넷에서 접근하려면 `sg.tf` 의 `cidr_blocks` 를 조정하세요.
- **`alb-http` 의 8080 리스너**: 보안 그룹에 8080 인바운드 규칙이 없어 VPC 안에서도 8080 으로 접근할 수 없습니다. 확인하려면 `sg.tf` 에 8080 규칙을 추가하세요.
- **`alb-http` 의 443 리다이렉트**: 80 을 443 으로 돌리지만 443 리스너는 없습니다. 리다이렉트 동작만 보여 주는 예제입니다.
- **ACM 인증서 도메인**: `alb-https` 는 `*.opsnow.kr` 인증서를 찾습니다. 다른 도메인을 쓰려면 `data.tf` 의 `aws_acm_certificate.this.domain` 을 바꾸세요.
- **타깃 그룹 없음**: 예제는 `target_groups` 를 정의하지 않습니다. 실제 서비스에 연결하려면 모듈의 `target_groups` 와 `forward` 액션 리스너를 추가하세요.

## 디렉터리 구성

```
tfmodule-aws-alb/
├── GUIDE.md
├── simple/
├── alb-http/
└── alb-https/
```

| 파일 | 역할 |
|------|------|
| `main.tf` | `module "ctx"`(context) 와 ALB 모듈 호출, 리스너 정의 |
| `providers.tf` | Terraform·AWS provider 버전, provider 설정 (리전은 `module.ctx.region`) |
| `data.tf` | VPC, 퍼블릭 서브넷, (`alb-https`) ACM 인증서 조회 |
| `sg.tf` | ALB 보안 그룹 |
| `outputs.tf` | context, 퍼블릭 서브넷 ID |
| `tests/*.tftest.hcl` | mock provider 기반 plan 테스트 |
