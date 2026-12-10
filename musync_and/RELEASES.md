# Publicar uma versão Android

O atualizador consulta a release pública mais recente de `Ntzzn-Dev/Musync`.
Ele compara a tag da release com a versão instalada e baixa o primeiro arquivo
`.apk` anexado. Publique exatamente um APK por release.

## Como versionar

O campo `version` em `pubspec.yaml` tem o formato:

```yaml
version: MAJOR.MINOR.PATCH+BUILD
```

No estado atual do projeto, a versão é `6.5.0+1`.

- **PATCH**: correção compatível, como `6.5.1+2`.
- **MINOR**: funcionalidade nova compatível, como `6.6.0+2`.
- **MAJOR**: mudança incompatível, como `7.0.0+2`.
- **BUILD**: número inteiro do Android (`versionCode`); aumente a cada APK
  publicado. Ele deve ser maior que o de todas as versões já publicadas.

O nome da tag GitHub corresponde a `MAJOR.MINOR.PATCH`, sem `+BUILD`, e leva
`v` no início. Por exemplo, `version: 6.5.1+2` corresponde à tag `v6.5.1`.
Use somente números separados por pontos, pois o atualizador compara cada parte
numericamente. Não use sufixos como `-rc.1` nas releases estáveis.

## Gerar e publicar

1. Faça as alterações do app e atualize `version` em `pubspec.yaml` seguindo as
   regras acima.
2. Faça commit e envie o código para o GitHub. A release/tag deve apontar para
   o commit que contém essa versão.
3. Confira se `android/key.properties` e a keystore de release estão
   configurados localmente. Não os envie ao GitHub.
4. A partir da pasta `musync_and`, gere o APK:

   ```powershell
   flutter build apk --release
   ```

5. O arquivo gerado fica em
   `musync_and/build/app/outputs/flutter-apk/app-release.apk`.
6. No GitHub, abra **Releases** e escolha **Draft a new release**. No campo da
   tag, digite a nova tag (por exemplo, `v6.5.1`) e crie-a apontando para o
   commit enviado no passo 2.
7. Dê um título à release, escreva as notas, anexe `app-release.apk` e publique
   como release estável. Não marque como pré-lançamento nem deixe como rascunho:
   o app consulta a release pública mais recente.
8. Confira que a release publicada tem um único arquivo `.apk` anexado e que a
   tag corresponde à versão do `pubspec.yaml` sem o número `+BUILD`.

## Assinatura e dados dos usuários

O APK é assinado durante a build no seu computador; envie somente o APK
assinado. Mantenha a mesma keystore para todas as releases e guarde uma cópia
de segurança. O arquivo local `android/key.properties` e a keystore estão
ignorados pelo Git.

O Android só instala a atualização por cima quando o identificador do app
continua `br.com.nathandv.musync_and` e a assinatura é compatível com a da
versão instalada. Nessas condições, os dados do app são preservados. A
instalação ainda pede confirmação no Android.

**Atenção:** se `android/key.properties` não existir, o Gradle ainda usa a chave
de depuração local. Configure a keystore de release antes de publicar. Como as
builds anteriores usavam a chave de depuração, uma keystore nova pode não
atualizar instalações existentes; confira a compatibilidade da assinatura
antes da primeira release para evitar exigir desinstalação e perder os dados.
