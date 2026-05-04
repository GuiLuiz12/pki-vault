# Lab PKI Automatizado com Vault

Este lab cria uma PKI local no HashiCorp Vault, emite certificados TLS para `app.lab.local`, valida uma conexao HTTPS simples e automatiza o monitoramento e a renovacao antes da expiracao.

> Uso didatico: o Vault roda em modo desenvolvimento com token `root`. Nao use este modelo em producao.

## Pre-requisitos

- Linux, WSL ou macOS
- Docker com Docker Compose
- OpenSSL
- jq

O Vault CLI local e opcional. Se ele nao existir, os scripts executam o CLI dentro do container do Vault.

Execute os comandos abaixo a partir da raiz deste repositorio.

## 1. Subir o Vault

```bash
docker compose up -d
```

Acesse:

```text
http://localhost:8200
```

Login:

```text
Token: root
```

As variaveis padrao usadas pelos scripts sao:

```bash
export VAULT_ADDR='http://127.0.0.1:8200'
export VAULT_TOKEN='root'
```

## 2. Criar a PKI Root CA

```bash
./scripts/setup_pki.sh
```

O script executa:

- habilita o engine `pki`
- configura `max-lease-ttl=87600h`
- gera Root CA interna com `common_name=lab.local`
- configura URLs de CA e CRL
- cria a role `web` com `allowed_domains=lab.local`, subdominios permitidos e `max_ttl=72h`

## 3. Emitir certificado

```bash
./scripts/issue_cert.sh
```

Arquivos gerados:

```text
certs/cert.pem
certs/key.pem
certs/ca.pem
out/cert.json
```

Validacao manual:

```bash
openssl x509 -in certs/cert.pem -text -noout
```

Resultado esperado:

- `Subject` contem `app.lab.local`
- `Issuer` contem `lab.local`
- validade maxima de 72 horas

## 4. Simular aplicacao HTTPS

Em um terminal:

```bash
./scripts/tls_server.sh
```

Em outro terminal:

```bash
./scripts/validate_tls.sh
```

Resultado esperado:

- handshake TLS funcionando
- cadeia validada com `certs/ca.pem`
- certificado emitido pelo Vault

## 5. Monitorar expiracao

```bash
./scripts/check_cert.sh
```

Saida esperada:

```text
Expira em N dias (N horas)
subject=...
issuer=...
notAfter=...
```

Se faltar menos de dois dias, o script mostra:

```text
[ALERTA] Certificado prestes a expirar!
```

Para alterar o limite:

```bash
ALERT_DAYS=1 ./scripts/check_cert.sh
```

## 6. Renovacao automatizada

```bash
./scripts/renew_cert.sh
```

Por padrao, o script so renova se o certificado expirar em menos de 48 horas ou se `certs/cert.pem` nao existir.

Para testar renovacao com outro limite:

```bash
RENEW_THRESHOLD_HOURS=72 ./scripts/renew_cert.sh
```

Exemplo de cron a cada 6 horas:

```cron
0 */6 * * * cd /caminho/para/pki-vault && ./scripts/renew_cert.sh >> out/renew.log 2>&1
```

## 7. Teste de falha

Reduza temporariamente o TTL maximo da role:

```bash
docker compose exec -T \
  -e VAULT_ADDR=http://127.0.0.1:8200 \
  -e VAULT_TOKEN=root \
  vault vault write pki/roles/web \
  allowed_domains="lab.local" \
  allow_subdomains=true \
  max_ttl="1h"
```

Emita um novo certificado:

```bash
./scripts/issue_cert.sh
```

Valide a nova expiracao:

```bash
./scripts/check_cert.sh
```

Apos expirar, a conexao TLS deve falhar na validacao. Execute a renovacao para recuperar:

```bash
RENEW_THRESHOLD_HOURS=2 ./scripts/renew_cert.sh
./scripts/tls_server.sh
./scripts/validate_tls.sh
```

Restaure o TTL original da role:

```bash
docker compose exec -T \
  -e VAULT_ADDR=http://127.0.0.1:8200 \
  -e VAULT_TOKEN=root \
  vault vault write pki/roles/web \
  allowed_domains="lab.local" \
  allow_subdomains=true \
  max_ttl="72h"
```

## Entregavel do lab

O aluno deve apresentar evidencias de:

- PKI funcionando no Vault
- certificado emitido em `certs/cert.pem`
- servidor TLS respondendo em `localhost:8443`
- monitoramento de expiracao com `check_cert.sh`
- renovacao automatizada com `renew_cert.sh`

## Limpeza

Para parar o Vault:

```bash
docker compose down
```

Para remover certificados locais gerados:

```bash
rm -f certs/*.pem out/*.json out/*.log
```
