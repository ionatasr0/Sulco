# Sulco

O player para ouvir um disco inteiro prestando atenção. Android 11 ou mais novo, feito em Flutter.

## O que já tem (0.1)

- Junta as músicas do celular e do cartão em discos, sem mexer nos arquivos.
- Estante, disco com lados A e B, busca e avulsas.
- Vitrola: o disco gira, o braço acompanha a música e os controles somem depois de 5 segundos.
- Fila com a ordem: faixa atual, escolhidas por você, resto do disco.
- Toca com a tela apagada, com controles na notificação, e volta de onde parou.

## O que falta

Letras, Não Perturbe, marcar trecho, juntar discos separados por engano e música online.

## Como sai o APK

Cada envio para o GitHub roda **Compilar APK** em Actions. O arquivo fica em *Artifacts*, como `Sulco-APK`.

A pasta `android/` é criada na hora da compilação. O que é nosso fica em `android_overlay/`.

`signing/teste.keystore` é uma chave **pública, só de teste**. A versão final precisa de outra chave, guardada fora do repositório.
