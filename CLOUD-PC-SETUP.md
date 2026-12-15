# Cloud PC temporário no navegador

Este workflow cria dois runners GitHub Actions simultâneos: um Windows que hospeda a sessão RDP e um Ubuntu que executa Apache Guacamole + Nginx. O gateway é publicado por Tailscale Funnel em HTTPS.

## Secrets necessários no repositório

Abra **Settings → Secrets and variables → Actions → New repository secret** no repositório `browser-rdp-gateway`.

1. `ASTRA_CORE_PASSWORD`: copie o mesmo valor que você já usa como secret no repositório `pcs`. Secrets do GitHub não são compartilhados automaticamente entre repositórios.
2. `TAILSCALE_AUTHKEY`: crie uma chave de autenticação no painel do Tailscale. Para a GitHub Action, use uma chave **reusable**, **ephemeral** e, se o tailnet exigir aprovação de dispositivos, **pre-approved**. A chave deve ter identidade de tag permitida pela política do tailnet.

Não cole essas chaves no código, nos Issues ou no chat.

## Habilitar Funnel

No painel administrativo do Tailscale, confirme que:
- MagicDNS está habilitado.
- HTTPS certificates estão habilitados.
- Tailscale Funnel está permitido pela política de acesso do tailnet para os nós criados pelo workflow.

O Tailscale Funnel publica o gateway na internet. A autenticação do Guacamole usa o login `AstraCore` e a senha configurada em `ASTRA_CORE_PASSWORD`. Use uma senha forte e exclusiva.

## Iniciar

1. Abra a aba **Actions** deste repositório.
2. Escolha **Cloud PC no navegador (Windows + Guacamole + Tailscale)**.
3. Clique em **Run workflow**.
4. Aguarde os dois jobs. Quando o job Gateway publicar o link, abra o resumo da execução e clique em **ABRIR MEU PC NO NAVEGADOR**.
5. Entre no Guacamole com usuário `AstraCore` e a senha do secret `ASTRA_CORE_PASSWORD`. Depois selecione **Meu PC Windows**.

No celular, o Guacamole oferece gestos de toque para mouse e rolagem. O botão Tela cheia expande a área do desktop.

## Duração e limitações

- Os dois runners são temporários; o workflow os mantém ativos por até 350 minutos (5h50) ou até você cancelar a execução.
- O Windows é um runner GitHub hospedado, não um PC dedicado. Não há GPU dedicada garantida, armazenamento persistente ou desempenho de cloud gaming.
- Arquivos locais do runner são descartados ao final da execução.
- O link HTTPS só aparece se o Tailscale aceitar a autenticação e a política permitir Funnel.
- Se qualquer job falhar, abra os logs desse job; erros de segredo ausente, política Funnel ou aprovação do dispositivo precisam ser corrigidos no painel correspondente.

## Segurança

O gateway fica acessível publicamente pelo endereço HTTPS, protegido pelo login do Guacamole. Não compartilhe o link nem a senha. Cancele a execução quando terminar para encerrar o desktop e o gateway.
