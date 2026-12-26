# workshop-infra-db

Banco de dados do **Workshop Management System**, o sistema de gestão de oficina mecânica do Tech Challenge FIAP
(pós-graduação em Software Architecture, turma 17SOAT): RDS MySQL na AWS Academy Learner Lab.

Este é um dos 4 repositórios do projeto (ADR-010):

| Repositório | Responsabilidade |
|---|---|
| [`workshop-management-system`](https://github.com/workshop-ms-soat17/workshop-management-system) | Aplicação (Java/Spring), migrations Flyway, manifestos Kubernetes e documentação de arquitetura |
| [`workshop-infra-k8s`](https://github.com/workshop-ms-soat17/workshop-infra-k8s) | VPC, subnets, NAT Gateway, cluster EKS e node group |
| **`workshop-infra-db`** (este) | Banco RDS MySQL, o contrato de conexão publicado no cluster e a senha do usuário somente-leitura da Lambda |
| [`workshop-auth-lambda`](https://github.com/workshop-ms-soat17/workshop-auth-lambda) | Autenticação de cliente por CPF (Lambda) |

## Tecnologias

- Terraform `1.16.6`; providers `hashicorp/aws` `~> 6.69.0`, `hashicorp/kubernetes` `~> 3.3.0` e `hashicorp/random`
  `~> 3.9.0` (versões exatas e checksums em `.terraform.lock.hcl`);
- AWS RDS MySQL `8.4` (`db.t3.micro`, 20 GiB `gp3`, criptografado), na subnet privada;
- state remoto em S3 com `use_lockfile`, no mesmo bucket do `workshop-infra-k8s`, chave `infra-db/terraform.tfstate`;
- GitHub Actions ([.github/workflows/terraform.yml](.github/workflows/terraform.yml)).

O motivo da escolha do MySQL está na ADR-001 do repositório da aplicação. O schema (tabelas) **não** é criado aqui:
ele é criado e evoluído pelas migrations Flyway da aplicação no primeiro start.

## O que é criado

```
 workshop-infra-k8s (state)  ──▶  VPC, subnets privadas, security group dos nodes, endpoint do cluster
                                         │
 workshop-infra-db ──────────────────────┤
   ├── security group workshop-rds: porta 3306 aceita só o security group dos nodes do EKS
   ├── RDS workshop-mysql, banco workshop_hml, sem IP público
   ├── parâmetro SSM /workshop/hml/customer-auth/db-reader-password (SecureString, lido pela Lambda)
   └── no cluster: namespace workshop
         ├── ConfigMap workshop-db  (DB_URL)
         └── Secret    workshop-db  (DB_USERNAME, DB_PASSWORD, APP_CUSTOMER_AUTH_DB_READER_PASSWORD;
                                     senhas geradas pelo Terraform)
```

- Os dados de rede e do cluster vêm do state do `workshop-infra-k8s` (`terraform_remote_state`), nunca de cópia
  manual. Por isso este repositório só pode ser aplicado **depois** do `workshop-infra-k8s`.
- O ConfigMap e o Secret `workshop-db` são o **contrato com a aplicação**: o overlay `k8s/overlays/aws` da aplicação
  lê esses nomes. A senha só existe no state (S3 criptografado) e no Secret do Kubernetes.
- **Usuário somente-leitura da Lambda de CPF** (`customer_auth_reader`): este repositório só gera a senha e a entrega
  às duas pontas, o Secret `workshop-db` (a aplicação **cria** o usuário depois das migrations, com `SELECT` só na
  view `customer_auth_view`) e o parâmetro SSM (a Lambda **se conecta** com ela). O Terraform não cria o usuário porque
  o runner do GitHub não alcança o RDS, que fica em subnet privada.
- Outputs lidos pelo `workshop-auth-lambda`: `db_address`, `db_port`, `database_name`, `rds_security_group_id`,
  `db_reader_username` e `db_reader_password_parameter` (o **nome** do parâmetro, nunca a senha).
- O banco se chama `workshop_hml` porque o projeto tem um ambiente único, o `hml` (RFC-003 e ADR-010).
- Ambiente descartável: sem backup automático, sem snapshot final e sem proteção contra exclusão, para o `destroy`
  remover tudo o que consome crédito.

## Ordem de provisionamento

```
workshop-infra-k8s  →  workshop-infra-db  →  aplicação (cd-aws.yml)  →  workshop-auth-lambda
```

Se este repositório for aplicado antes do `workshop-infra-k8s`, a pipeline para no início com a mensagem
"workshop-infra-k8s is not applied in this lab session" e não cria nada.

## Pipeline

| Evento | O que roda |
|---|---|
| Pull Request para `dev` ou `main` | `Terraform static checks` (`fmt`, `validate`, sem credenciais; check obrigatório) e `Terraform plan` |
| Push na `main` (merge de PR) | `apply` automático |
| **Run workflow** (`workflow_dispatch`) a partir de `dev` ou `main` | `apply` ou `destroy` |

Com o lab desligado, o `plan` é pulado com um aviso no resumo da execução. Com o lab ligado, o plano completo fica no
artefato `terraform-plan` por 7 dias, com o número da conta trocado por `<conta>`. `apply` e `destroy` usam o
environment `hml` (só `dev` e `main`) e nunca rodam ao mesmo tempo.

## Início de cada sessão do lab

Siga a seção "Início de cada sessão do lab" do README do
[`workshop-infra-k8s`](https://github.com/workshop-ms-soat17/workshop-infra-k8s#início-de-cada-sessão-do-lab): as
credenciais e o `TF_STATE_BUCKET` ficam na Organization e valem para os dois repositórios.

## Deploy

1. Confirme que o `apply` do `workshop-infra-k8s` terminou nesta sessão.
2. **Actions → Terraform → Run workflow**, branch `dev` (validação) ou `main`, `action` = `apply`.
3. Espere cerca de 8 minutos. O resumo mostra a instância RDS e o namespace.
4. Em seguida, faça o deploy da aplicação (`cd-aws.yml` no repositório da aplicação), que cria a view e o usuário
   somente-leitura, e só depois aplique o `workshop-auth-lambda`.

O merge de um PR na `main` faz o mesmo automaticamente. Promova para a `main` só com o lab ligado.

## Destroy (fim da sessão)

1. Destrua antes o `workshop-auth-lambda`: este `destroy` **recusa** enquanto a Lambda tiver recursos (ela tem uma
   regra de entrada no security group do RDS).
2. **Actions → Terraform → Run workflow**, `action` = `destroy`, `confirm` = `hml`.
3. O `destroy` apaga o namespace `workshop` e, com ele, a aplicação. Depois apaga o RDS. O load balancer
   é do `workshop-infra-k8s` e sai com ele.
4. Em seguida, destrua o `workshop-infra-k8s`, que recusa o destroy enquanto este repositório tiver recursos.

## Recuperação

**State travado:** igual ao `workshop-infra-k8s`, mas o `init` usa este repositório:

```powershell
terraform init -backend-config="bucket=<valor de TF_STATE_BUCKET>"
terraform force-unlock <ID>
```

**Cluster destruído antes do banco** (o destroy deste repositório para com "cluster is gone"): a pipeline do
`workshop-infra-k8s` impede essa ordem, então isso só acontece se alguém destruir o cluster fora dela. Sem o state do
cluster, o Terraform deste repositório nem consegue configurar os providers. Apague no console, nesta ordem: o RDS
`workshop-mysql`, o DB subnet group `workshop-db` e o security group `workshop-rds`. Depois apague o objeto
`infra-db/terraform.tfstate` do bucket, para o próximo `apply` começar do zero.

## Documentação

A documentação transversal fica no repositório da aplicação (ADR-010, opção D2):

- [ADR-001: escolha do banco de dados](https://github.com/workshop-ms-soat17/workshop-management-system/blob/dev/docs/adr/ADR-001-escolha-do-banco-de-dados.md)
- [ADR-010: repositórios e CI/CD da fase 3](https://github.com/workshop-ms-soat17/workshop-management-system/blob/dev/docs/adr/ADR-010-repositorios-e-ci-cd-da-fase-3.md)
- [Feature `terraform-pipeline-delivery`](https://github.com/workshop-ms-soat17/workshop-management-system/tree/dev/docs/features/platform/terraform-pipeline-delivery)
