# CONSART Entregas

App Flutter (Android e iOS) para o motorista fazer as entregas do ERP Infinity:
rotas do dia montadas a partir de pedidos, orçamentos e NF-e, ordem das paradas,
navegação pelo Google Maps / Waze e **canhoto digital** (nome e documento de quem
recebe, assinatura na tela, foto opcional, GPS e horário).

Usa o módulo de Entregas do ERP (`/api/delivery-trips`, mesmo usado pela tela web).
O canhoto digital precisa do ERP com o PR "Entregas: canhoto digital nas paradas".

## Telas
- **Rotas**: rotas do dia (o motorista vê as dele quando o e-mail do usuário é o mesmo do funcionário cadastrado como motorista).
- **Rota**: paradas em ordem (arrastar para reordenar), iniciar / finalizar com km.
- **Parada**: cliente, endereço, itens, navegar, ligar, WhatsApp, "Não entregue".
- **Canhoto**: assinatura + nome + CPF/RG + foto.
- **Nova rota**: data, motorista, veículo e documentos pendentes.
- **Pendentes** e **Canhotos**: consulta.

## Download (Android)
https://github.com/consartAdmin/delivery-app/releases/latest/download/consart-entregas.apk

## Build
Cada push na `main` gera o APK (GitHub Actions, `build-apk.yml`) e, com os
secrets da App Store Connect configurados, envia para o TestFlight (`ios-testflight.yml`,
bundle `br.com.consart.entregas`).
