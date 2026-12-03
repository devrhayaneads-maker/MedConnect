<div align="center">

# 🩺 MedConnect 

### Agenda Médica Inteligente

*"Conexão direta com o seu bem-estar!"*

<img src="assets/images/medconnect_logo.jpeg" alt="MedConnect Logo" width="280"/>

</div>

---

## 📖 Sobre

Versão **Flutter/Dart** do MedConnect, projeto acadêmico do curso de
**Análise e Desenvolvimento de Sistemas (UNIVIÇOSA)**, originalmente
desenvolvido em HTML, CSS e JavaScript. Toda a identidade visual e os
fluxos do protótipo foram preservados, e evoluíram para um app real com
**backend em Firebase**: chat em tempo real, notificações, anexos de
imagem/áudio, busca de clínicas reais de Viçosa/MG e instalação via QR
Code.

## ✨ Funcionalidades

| Tela | O que faz |
| :--- | :--- |
| **Início** | Saudação dinâmica (bom dia/tarde/noite), contador real de consultas futuras, ações rápidas e card da próxima consulta com cancelamento (confirmação + Desfazer) |
| **Consultas** | Filtros Todas / Futuras / Realizadas / Canceladas, badges de status e cancelamento com **confirmação + Desfazer** |
| **Mensagens** | Chat em **tempo real** (Firestore) com **emojis**, **áudio** (gravar/tocar), **anexo de imagem**, **status de leitura** (✓ enviado / ✓✓ entregue / ✓✓ azul visto) e **notificação local** quando chega mensagem nova. Filtro Todas/Não lidas, busca por clínica, contador de não lidas |
| **Clínicas** | Busca por nome ou especialidade entre **clínicas, hospitais, laboratórios, farmácias e consultórios reais de Viçosa, MG** (dados verdadeiros, curados manualmente), com agendamento real (especialidade, data e hora) |
| **Aviso de versão nova** | Ao abrir, o app confere o `version.json` publicado e oferece o download quando existe uma versão mais nova |
| **Perfil** | Nome e e-mail editáveis, guardados no aparelho, e foto que vale até fechar o app; menu completo; "Notificações" mostra um **badge com a contagem de não lidas** e abre as mensagens filtradas; "Sair" pede confirmação |

## 🔥 Backend (Firebase)

O app usa Firebase no **plano gratuito (Spark)** — sem custo, sem cartão de crédito:

- **Authentication** (anônimo): identifica a usuária sem precisar de tela de login.
- **Firestore**: conversas/mensagens do chat e a coleção pública de clínicas, sincronizados em tempo real.
- **Hosting**: página de download do APK e o arquivo com a versão mais nova do app.

A notificação de mensagem nova é local, disparada pelo próprio app com o
`flutter_local_notifications` (não usa Cloud Messaging).

Duas features do roadmap original dependeriam de **Cloud Functions** e
**Firebase Storage**, que exigem o plano pago (Blaze) — para manter o
projeto 100% gratuito, foram resolvidas de outra forma:

- **Resposta automática da clínica**: simulada pelo próprio app (delay + auto-resposta), não por um servidor.
- **Anexos de imagem/áudio**: guardados no armazenamento local do aparelho (`path_provider`), só a referência fica no Firestore.

### Lista de clínicas

O app só lê a coleção `clinics`: a escrita é bloqueada em `firestore.rules`.
Se ela vier vazia ou a leitura falhar, o app usa a lista local de
`lib/data/clinics_seed.dart`.

Quando essa lista mudar, quem tem acesso ao projeto no Firebase envia a
versão nova para o Firestore com o script `tool/upload_clinics.dart`:

```bash
dart run tool/upload_clinics.dart            # só mostra o que seria feito
dart run tool/upload_clinics.dart --gravar   # grava a lista
```

Com `--gravar --apagar-extras`, ele também apaga da coleção o que não está
na lista. Antes de rodar, coloque na variável de ambiente `FIRESTORE_TOKEN`
o token que o comando `gcloud auth print-access-token` mostra (no
PowerShell, `$env:FIRESTORE_TOKEN = "token"`). Sem o gcloud instalado, dá
para rodar esse comando no navegador, em https://shell.cloud.google.com.

### Limitações conhecidas

- As **consultas** ficam na memória do app, a partir dos dados de exemplo de
  `lib/data/mock_data.dart`: ao fechar e abrir, elas voltam ao início.
- A **primeira abertura** precisa de internet, para criar a identificação
  anônima. Sem ela, o app mostra uma tela para tentar de novo.
- `firebase_messaging`, `qr_flutter` e `permission_handler` estão no
  `pubspec.yaml`, mas não são importados em `lib/` nem em `tool/`. Antes de
  remover, é preciso testar num Android: o manifesto desses pacotes pode dar
  permissões ao app (o do `firebase_messaging` declara internet e
  notificações, por exemplo).

## 📱 Baixar o app (QR Code)

O APK é publicado no Firebase Hosting e pode ser baixado por qualquer
pessoa, sem convite:

**https://medconnect-r71.web.app**

A página mostra um QR Code (gerado localmente por
`tool/generate_qr_svg.dart`, sem serviço externo) que já aponta direto
para o download do `.apk`.

## 🌐 Ver no navegador

Também dá para abrir o app direto no navegador, sem instalar nada:

**https://devrhayaneads-maker.github.io/MedConnect/**

Essa versão web fica na pasta `docs/` e é publicada no GitHub Pages pelo
workflow `.github/workflows/pages.yml` a cada push na `main`. Para gerar de novo:

```bash
flutter build web --release --base-href /MedConnect/ -o docs
```

## 🏗️ Arquitetura

```
lib/
├── main.dart                  # Ponto de entrada: Firebase.initializeApp, login anônimo, notificações
├── app.dart                   # MaterialApp + injeção de dependências (AppScope)
├── firebase_options.dart      # Gerado pelo FlutterFire CLI
├── core/
│   ├── theme/                 # Cores (fiéis ao CSS original) e tema Material 3
│   └── utils/                 # Formatação de datas pt-BR sem dependências
├── models/                    # Appointment, Clinic, Conversation/ChatMessage (imutáveis)
├── data/                      # Dados mock (consultas) e clínicas reais curadas (clinics_seed.dart)
├── services/                  # AuthService, NotificationService, AttachmentStorage, UpdateService
├── repositories/              # Acesso ao Firestore (ConversationsRepository, ClinicsRepository)
├── controllers/               # Estado reativo (ChangeNotifier) + AppScope
├── screens/                   # Uma pasta por tela (home, consultas, mensagens, clínicas, perfil, abertura sem internet)
└── widgets/                   # Componentes reutilizáveis (cards, badges, banner de desfazer...)
```

Decisões de projeto:

- **Estado com `ChangeNotifier` + `ListenableBuilder`** e injeção via
  `InheritedWidget` (`AppScope`) — sem Provider/Bloc/Riverpod, mesmo
  padrão do protótipo original, agora alimentado por streams do
  Firestore em vez de listas fixas em memória.
- **Camada de repositório** (`lib/repositories/`) isola o Firestore dos
  controllers, que continuam expondo a mesma API simples de antes
  (`filtered`, `byId`, `sendMessage`, `markAsRead`...).
- **Material 3** com paleta extraída do `style.css` original
  (`--primary: #009879`, fundos, badges de status, chips lavanda etc.).
- **Modelos imutáveis** com `copyWith`, enums para status/tipo/filtros.
- **Formatação pt-BR própria** (`15 de abr. de 2026`, `Ontem`,
  `10/05/2026`), idêntica à exibida no protótipo.
- **Banner de "Desfazer" próprio** (`widgets/undo_banner.dart`, via
  `Overlay` + `Timer`) no lugar do `SnackBar` padrão do Flutter, que
  não fechava sozinho de forma confiável em alguns aparelhos.

## 📦 Principais pacotes usados

| Pacote | Para quê |
| :--- | :--- |
| `firebase_core`, `firebase_auth`, `cloud_firestore` | Backend: autenticação anônima e banco de dados em tempo real |
| `flutter_local_notifications` | Notificação local de novas mensagens |
| `emoji_picker_flutter` | Emojis no chat |
| `record`, `just_audio` | Gravar e tocar mensagens de áudio |
| `image_picker` | Foto de perfil e anexos de imagem no chat |
| `path_provider` | Armazenamento local dos anexos |
| `shared_preferences` | Nome e e-mail do perfil guardados no aparelho |
| `package_info_plus`, `http`, `url_launcher` | Aviso de versão nova e link para o download (o `http` também envia a lista de clínicas em `tool/upload_clinics.dart`) |
| `flutter_localizations` | Calendário, relógio e botões do sistema em português |
| `qr` (dev) | Geração do QR Code de instalação |
| `fake_cloud_firestore` (dev) | Testes do app e das regras sem depender do Firebase real |

## 🚀 Como executar

Pré-requisito: [Flutter](https://docs.flutter.dev/get-started/install)
3.32 ou superior instalado.

```bash
# 1. Instale as dependências
flutter pub get

# 2. Configure o Firebase (gera lib/firebase_options.dart) —
#    exige a Firebase CLI instalada e logada (firebase login)
dart pub global activate flutterfire_cli
flutterfire configure

# 3. Execute
flutter run
```

Para rodar os testes (o app abre, navega entre as abas e constrói sem erro,
a lista de clínicas, as conversas sem internet e a regra que só deixa ler as
clínicas):

```bash
flutter test
```

Para gerar e publicar o APK (Firebase Hosting):

```bash
flutter build apk --release
# copie build/app/outputs/flutter-apk/app-release.apk para public/medconnect.apk.bin
firebase deploy --only hosting
```

Para publicar as regras do Firestore:

```bash
firebase deploy --only firestore:rules
```

A partir da 1.1.1, o app só lê as clínicas. As versões anteriores gravavam a
lista ao abrir e, com a escrita bloqueada, deixam de mostrar as clínicas. Por
isso, publique primeiro o app novo (web e APK) e só depois as regras.

## 🔄 Mapa da conversão (HTML → Flutter)

| Original | Flutter |
| :--- | :--- |
| `html/index.html` | `screens/home/home_screen.dart` |
| `html/consultas.html` | `screens/appointments/appointments_screen.dart` |
| `html/mensagens.html` | `screens/messages/messages_screen.dart` (+ `chat_screen.dart`) |
| `html/clinicas.html` | `screens/clinics/clinics_screen.dart` (+ `booking_sheet.dart`) |
| `html/perfil.html` | `screens/profile/profile_screen.dart` |
| `css/style.css` (variáveis) | `core/theme/app_colors.dart` / `app_theme.dart` |
| `js/app.js` (filtros, busca, cancelamento) | `controllers/*.dart` |
| `.bottom-nav` | `NavigationBar` (Material 3) em `screens/shell/app_shell.dart` |

## 👨‍💻 Equipe

| Integrante | Função |
| :--- | :--- |
| Pedro Henrique Silva Dias | CEO |
| Henrique Lucrécio | Product Owner |
| Rayanne Fernandes | Scrum Master |
| Anthony Araújo | Desenvolvedor |
| Marina Vieira | Desenvolvedora |
| Rhayane Freitas | Desenvolvedora |
| Alice Risso | Designer |

## 📚 Informações Acadêmicas

- **Disciplina:** Design de Interação
- **Curso:** Análise e Desenvolvimento de Sistemas (ADS)
- **Instituição:** UNIVIÇOSA
- **Ano:** 2026

## 📄 Licença

Projeto desenvolvido para fins acadêmicos.
