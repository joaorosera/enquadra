# Enquadra

Câmera pra iPhone que acha a foto dentro da cena, guia a mira até ela, dá o zoom e sugere filme e ajustes. Tudo roda no aparelho.

## Instalar só com o iPhone (de graça, iOS 27, conta Apple brasileira)

1. No Safari, abre [altstore.io/download](https://altstore.io/download) e instala a AltStore PAL. Libera em Ajustes quando pedir.
2. Dentro dela, baixa a **AltStore Classic**. Liga o Modo de Desenvolvedor em Ajustes > Privacidade e Segurança.
3. Instala o **LocalDevVPN** pela App Store.
4. Na AltStore Classic: Settings > **Set up Remote AltServer** e segue o guia. Entra com o Apple ID.
5. Com Wi-Fi e LocalDevVPN ligados, baixa o `Enquadra.ipa` em [Releases](https://github.com/joaorosera/enquadra/releases/tag/ipa) e abre em My Apps > **+**.

O app vale 7 dias. Pra renovar: My Apps > Refresh All, com Wi-Fi e LocalDevVPN ligados.

## Instalar no iPhone (de graça, pelo Windows)

1. Baixa o `Enquadra.ipa` em [Releases](https://github.com/joaorosera/enquadra/releases/tag/ipa).
2. Instala o [Sideloadly](https://sideloadly.io) e o iTunes do site da Apple (não o da Microsoft Store).
3. Liga o iPhone no cabo, abre o Sideloadly, arrasta o `.ipa`, põe teu Apple ID e clica em Start.
4. No iPhone: Ajustes > Geral > VPN e Gerenciamento de Dispositivo > teu Apple ID > Confiar.
5. Ajustes > Privacidade e Segurança > Modo de Desenvolvedor > Ativar. O iPhone reinicia.

Com Apple ID grátis o app vale 7 dias. Depois é só repetir o passo 3, sem apagar o app.

## Código

- `App/Nucleo`: regras puras (buscador, rastreador, filmes, poses). Filme novo é uma linha em `Filmes.swift`; pose nova, uma em `Poses.swift`.
- `App/Olho.swift`: reconhecimento com o Vision da Apple.
- `App/Cerebro.swift`: o fluxo procurar > mirar > zoom > pronto.
- `App/Foto.swift`: revelação, molduras e gravação em Fotos.

Cada push compila no GitHub Actions e atualiza o `.ipa`.
