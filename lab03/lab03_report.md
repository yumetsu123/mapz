# Лабораторна робота №3. Побудова діаграм об'єктів, компонентів та розгортання

**Студент:** Грицай Іван Вікторович, ІПЗ-23-5 · **Предметна область:** Платформа для змагань з програмування (`CodeArena`, див. [lab01](../lab01/lab01_report.md))

## 1. Мета

Побудувати три взаємопов'язані структурні UML-діаграми для платформи `CodeArena` — діаграму об'єктів, діаграму компонентів та діаграму розгортання — забезпечивши повну відповідність екземплярів, модулів і фізичних артефактів доменній моделі класів із Лабораторної роботи №2 та зовнішнім системам із Лабораторної роботи №1.

## 2. Вихідні дані

Основою моделювання є узгоджені артефакти попередніх лабораторних робіт:
- діаграма варіантів використання [lab01_usecase.puml](../lab01/lab01_usecase.puml) (актори, сценарії `UC01`–`UC19`, зовнішні системи `SandboxRunner` і `PlagiarismEngine`);
- діаграма класів [lab02_classes.puml](../lab02/lab02_classes.puml) (16 класів, інтерфейс `Auditable`, усі типи відношень і множинності);
- єдиний словник моделі [glossary.md](../glossary.md) (перелік атрибутів, типів та 8 перелічень статусів).

## 3. Виконання

### 3.1. Діаграма об'єктів

Файл: [lab03_objects.puml](lab03_objects.puml)

```plantuml
@startuml
skinparam linetype polyline
skinparam nodesep 50
skinparam ranksep 60

object "contest1 : Contest" as contest1 {
  id = "cnt-2026-fall"
  title = "CodeArena Autumn Cup 2026"
  startTime = "2026-10-15T10:00:00Z"
  endTime = "2026-10-15T15:00:00Z"
  freezeTime = "2026-10-15T14:00:00Z"
  scoringFormat = ICPC
  participationType = Individual
  allowedLanguages = ["cpp20", "python3", "java21"]
  maxSubmissionSizeKb = 64
  status = Running
}

object "problemA : Problem" as problemA {
  id = "prb-101"
  code = "A"
  title = "Найкоротший маршрут у мережі"
  statement = "Знайти мінімальну вагу шляху від вершини 1 до N."
  timeLimitMs = 1000
  memoryLimitMb = 256
  checkerType = TokenMatch
  referenceSolution = "ref_dijkstra.cpp"
}

object "tc1 : TestCase" as tc1 {
  id = "tc-101-1"
  orderIndex = 1
  inputData = "4 4; 1 2 3; 2 4 5; 1 3 1; 3 4 2"
  expectedOutput = "3"
  isSample = true
}

object "tc2 : TestCase" as tc2 {
  id = "tc-101-2"
  orderIndex = 2
  inputData = "100000 200000; ..."
  expectedOutput = "482910"
  isSample = false
}

object "sub402 : Submission" as sub402 {
  id = "sub-402"
  sourceCode = "#include <iostream> // O(V^2) solution"
  language = "cpp20"
  submittedAt = "2026-10-15T11:24:10Z"
  status = Rejected
  executionTimeMs = 1002
  memoryUsedMb = 48
  compilerLog = ""
}

object "run1 : TestRunResult" as run1 {
  id = "run-402-1"
  passed = true
  verdictCode = Accepted
  timeMs = 14
  memoryMb = 12
}

object "run2 : TestRunResult" as run2 {
  id = "run-402-2"
  passed = false
  verdictCode = TimeLimitExceeded
  timeMs = 1002
  memoryMb = 48
}

contest1 -- problemA : містить
problemA -- tc1 : складається з
problemA -- tc2 : складається з
contest1 -- sub402 : належить
problemA -- sub402 : стосується
sub402 -- run1 : складається з
sub402 -- run2 : складається з
run1 -- tc1 : виконується на
run2 -- tc2 : виконується на
@enduml
```

#### Пояснення фрагмента та відповідності діаграмі класів (ЛР 2)
Діаграма фіксує конкретний момент перевірки розв'язку `sub402` під час активного індивідуального раунду `CodeArena Autumn Cup 2026` (`UC07`–`UC09`). Обрано фрагмент із **5 класів** діаграми ЛР 2 (`Contest`, `Problem`, `TestCase`, `Submission`, `TestRunResult`), розгорнутий у **7 екземплярів**, що охоплює всі три структурні типи зв'язків:
- **Агрегація** (`Contest o-- Problem`): лінк `contest1 -- problemA` показує включення задачі `A` до активного контесту.
- **Композиція** (`Problem *-- TestCase` та `Submission *-- TestRunResult`): лінки `problemA -- tc1`, `problemA -- tc2` та `sub402 -- run1`, `sub402 -- run2` розгортають множинність `1` до `0..*` у конкретні пари екземплярів.
- **Асоціації** (`Contest -- Submission`, `Problem -- Submission`, `TestRunResult --> TestCase`): кожен прогін `run1` і `run2` посилається на відповідний тестовий набір (`tc1` і `tc2`).

**Перевірка доменних інваріантів на конкретних значеннях:**
- усі імена атрибутів і типи значень збігаються з [lab02_classes.puml](../lab02/lab02_classes.puml) та розділом 3 [glossary.md](../glossary.md);
- час відправки `sub402.submittedAt = "2026-10-15T11:24:10Z"` лежить у межах вікна контесту `[10:00, 15:00]` і до заморозки `14:00`, а мова `"cpp20"` входить до `contest1.allowedLanguages`;
- на прикладному тесті `tc1` (`isSample = true`) розв'язок проходить за `14 мс` (`Accepted`), а на навантажувальному тесті `tc2` (`isSample = false`) перевищує `problemA.timeLimitMs = 1000` (`timeMs = 1002`), отримуючи `verdictCode = TimeLimitExceeded`, через що підсумковий статус сабміту стає `Rejected` із максимальним часом `1002 мс` і пам'яттю `48 МБ`.

*(Примітка: об'єкти `Participant` і `ProblemSetter` свідомо залишено поза межами цього 5-класового знімка, щоб сфокусувати діаграму на процесі перевірки розв'язку без візуального перевантаження.)*

### 3.2. Діаграма компонентів

Файл: [lab03_components.puml](lab03_components.puml)

```plantuml
@startuml
skinparam linetype polyline
skinparam nodesep 50
skinparam ranksep 65
skinparam componentStyle uml2

component "WebClient" as WebClient

package "CodeArena Platform" {
  component "ApiGateway" as ApiGateway
  component "IdentityService" as IdentityService
  component "ContestService" as ContestService
  component "SubmissionService" as SubmissionService
  component "JudgeOrchestrator" as JudgeOrchestrator
  component "FairnessService" as FairnessService

  queue "JudgeQueue" as JudgeQueue
  database "MainDatabase" as MainDB
}

component "SandboxRunner" as SandboxRunner <<external>>
component "PlagiarismEngine" as PlagiarismEngine <<external>>

interface "IGatewayApi" as IGatewayApi
interface "IIdentityApi" as IIdentityApi
interface "IContestApi" as IContestApi
interface "IScoreboardApi" as IScoreboardApi
interface "ISubmissionApi" as ISubmissionApi
interface "IFairnessApi" as IFairnessApi
interface "ISandboxApi" as ISandboxApi
interface "IPlagiarismApi" as IPlagiarismApi

' Надані інтерфейси (Provided — "льодяник")
ApiGateway -- IGatewayApi
IdentityService -- IIdentityApi
ContestService -- IContestApi
ContestService -- IScoreboardApi
SubmissionService -- ISubmissionApi
FairnessService -- IFairnessApi
SandboxRunner -- ISandboxApi
PlagiarismEngine -- IPlagiarismApi

' Необхідні інтерфейси (Required — "розетка", ball-and-socket)
WebClient --( IGatewayApi

ApiGateway --( IIdentityApi
ApiGateway --( IContestApi
ApiGateway --( ISubmissionApi
ApiGateway --( IFairnessApi

ContestService --( IIdentityApi

SubmissionService --( IContestApi
SubmissionService --( IScoreboardApi

JudgeOrchestrator --( IContestApi
JudgeOrchestrator --( ISubmissionApi
JudgeOrchestrator --( ISandboxApi

FairnessService --( ISubmissionApi
FairnessService --( IScoreboardApi
FairnessService --( IPlagiarismApi

' Залежності від черги повідомлень та сховища даних
SubmissionService ..> JudgeQueue : <<publish>>
JudgeOrchestrator ..> JudgeQueue : <<consume>>

IdentityService --> MainDB : SQL
ContestService --> MainDB : SQL
SubmissionService --> MainDB : SQL
FairnessService --> MainDB : SQL
@enduml
```

#### Перелік компонентів, інтерфейсів та охоплених класів ЛР 2

Систему декомпозовано на **7 внутрішніх компонентів** (`WebClient`, `ApiGateway`, `IdentityService`, `ContestService`, `SubmissionService`, `JudgeOrchestrator`, `FairnessService`) та **2 зовнішні компоненти** (`SandboxRunner`, `PlagiarismEngine`), доповнені брокером черги `JudgeQueue` і реляційним сховищем `MainDatabase`. Усі міжкомпонентні взаємодії оформлено контрактами «льодяник–розетка» (ball-and-socket), а асинхронна робота з чергою — залежностями `<<publish>>` / `<<consume>>`.

| Компонент | Надані інтерфейси (Provided) | Необхідні інтерфейси (Required) | Залежності / сховища | Охоплені класи ЛР 2 |
|---|---|---|---|---|
| `WebClient` | — | `IGatewayApi` | — | Клієнтський інтерфейс для акторів `Guest`–`Moderator` (ЛР 1) |
| `ApiGateway` | `IGatewayApi` | `IIdentityApi`, `IContestApi`, `ISubmissionApi`, `IFairnessApi` | — | Маршрутизація, перевірка JWT, rate limit (`UC08`) |
| `IdentityService` | `IIdentityApi` | — | `MainDatabase` (SQL) | `User`, `ProblemSetter`, `Moderator`, `Competitor`, `Participant`, `Team` |
| `ContestService` | `IContestApi`, `IScoreboardApi` | `IIdentityApi` | `MainDatabase` (SQL) | `Contest`, `Problem`, `TestCase`, `ScoreboardEntry`, `Clarification` |
| `SubmissionService` | `ISubmissionApi` | `IContestApi`, `IScoreboardApi` | `JudgeQueue` (`<<publish>>`), `MainDatabase` (SQL) | `Submission`, `TestRunResult` |
| `JudgeOrchestrator` | — | `IContestApi`, `ISubmissionApi`, `ISandboxApi` | `JudgeQueue` (`<<consume>>`) | Оркестрація виконання `Submission` на `TestCase` із формуванням `TestRunResult` |
| `FairnessService` | `IFairnessApi` | `ISubmissionApi`, `IScoreboardApi`, `IPlagiarismApi` | `MainDatabase` (SQL) | `Appeal`, `PlagiarismReport`, `AuditLogEntry`, `Auditable` |
| `SandboxRunner` (`<<external>>`) | `ISandboxApi` | — | — | Зовнішня ізольована пісочниця виконання коду (`UC09`) |
| `PlagiarismEngine` (`<<external>>`) | `IPlagiarismApi` | — | — | Зовнішній аналізатор схожості коду (`UC18`) |

**Архітектурні рішення:**
- **Відсутність циклічної синхронної залежності при перевірці коду:** `SubmissionService` приймає розв'язок, перевіряє ліміти через `IContestApi` і ставить завдання в `JudgeQueue` (`<<publish>>`); `JudgeOrchestrator` забирає завдання (`<<consume>>`), передає код і тести до `SandboxRunner` через `ISandboxApi` та фіксує підсумковий вердикт через `ISubmissionApi` (після чого `SubmissionService` оновлює рейтинг через `IScoreboardApi`).
- **Виділення `IScoreboardApi` окремо від `IContestApi`:** дозволяє `SubmissionService` і `FairnessService` оновлювати або виключати записи рейтингу, не залежачи від операцій редагування умов задач і контестів.
- **Повне покриття доменної моделі:** усі 16 класів і інтерфейс `Auditable` з ЛР 2 однозначно розподілені між чотирма доменними сервісами без дублювання відповідальності.

### 3.3. Діаграма розгортання

Файл: [lab03_deployment.puml](lab03_deployment.puml)

```plantuml
@startuml
skinparam linetype polyline
skinparam nodesep 55
skinparam ranksep 70

node "ClientDevice\n(Браузер користувача)" as ClientDevice <<device>> {
  artifact "codearena-spa.js" as SpaArt
}

node "EdgeServer\n(Nginx Reverse Proxy)" as EdgeServer <<executionEnvironment>> {
  artifact "nginx-proxy.conf" as NginxArt
  artifact "api-gateway.image" as GatewayArt
}

node "AppCluster\n(Docker Host — Backend)" as AppCluster <<device>> {
  node "core-api-container" as CoreApiNode <<container>> {
    artifact "identity-service.js" as IdentityArt
    artifact "contest-service.js" as ContestArt
    artifact "submission-service.js" as SubmissionArt
    artifact "fairness-service.js" as FairnessArt
  }

  node "judge-worker-container" as WorkerNode <<container>> {
    artifact "judge-orchestrator.js" as JudgeArt
  }

  node "broker-container" as BrokerNode <<container>> {
    artifact "redis-queue.image" as QueueArt
  }
}

node "DatabaseServer\n(PostgreSQL 16)" as DbServer <<device>> {
  artifact "codearena-db.pgdata" as DbArt
}

node "SandboxCluster\n(Isolated Docker / nsjail Pool)" as SandboxCluster <<external>> {
  artifact "sandbox-runner.image" as SandboxArt
}

node "PlagiarismServer\n(Зовнішній сервіс антиплагіату)" as PlagiarismServer <<external>> {
  artifact "plagiarism-engine-api.image" as PlagiarismArt
}

ClientDevice -- EdgeServer : HTTPS (TLS 1.3)
EdgeServer -- CoreApiNode : HTTP/2 (REST/JSON)
CoreApiNode -- BrokerNode : TCP (Redis / BullMQ)
BrokerNode -- WorkerNode : TCP (Redis / BullMQ)
WorkerNode -- CoreApiNode : HTTP/2 (Internal REST)
CoreApiNode -- DbServer : TCP/IP (PostgreSQL SSL)
WorkerNode -- SandboxCluster : gRPC / mTLS
CoreApiNode -- PlagiarismServer : HTTPS (REST API)
@enduml
```

#### Перелік вузлів, артефактів та відповідності компонентам

Інфраструктуру представлено **6 верхньорівневими вузлами** (із вкладеними Docker-контейнерами всередині `AppCluster`), що покривають клієнтський рівень, зворотний проксі, бекенд-кластер, БД та обидві зовнішні системи.

| Вузол (Node) | Тип / стереотип | Розгорнуті артефакти (`<<artifact>>`) | Реалізовані компоненти (Ч. 2) |
|---|---|---|---|
| `ClientDevice` | `<<device>>` (браузер користувача) | `codearena-spa.js` | `WebClient` |
| `EdgeServer` | `<<executionEnvironment>>` (Nginx) | `nginx-proxy.conf`, `api-gateway.image` | Роздача статики `WebClient`, `ApiGateway` |
| `AppCluster` → `core-api-container` | `<<device>>` → `<<container>>` | `identity-service.js`, `contest-service.js`, `submission-service.js`, `fairness-service.js` | `IdentityService`, `ContestService`, `SubmissionService`, `FairnessService` |
| `AppCluster` → `judge-worker-container` | `<<device>>` → `<<container>>` | `judge-orchestrator.js` | `JudgeOrchestrator` |
| `AppCluster` → `broker-container` | `<<device>>` → `<<container>>` | `redis-queue.image` | `JudgeQueue` |
| `DatabaseServer` | `<<device>>` (PostgreSQL 16) | `codearena-db.pgdata` | `MainDatabase` |
| `SandboxCluster` | `<<external>>` (Docker / nsjail pool) | `sandbox-runner.image` | `SandboxRunner` |
| `PlagiarismServer` | `<<external>>` (зовнішній сервіс) | `plagiarism-engine-api.image` | `PlagiarismEngine` |

#### Шляхи комунікації та протоколи

| Від вузла | До вузла | Протокол | Призначення |
|---|---|---|---|
| `ClientDevice` | `EdgeServer` | `HTTPS (TLS 1.3)` | Завантаження SPA та захищені API-запити користувачів |
| `EdgeServer` | `core-api-container` | `HTTP/2 (REST/JSON)` | Проксування автентифікованих запитів до бекенд-сервісів |
| `core-api-container` | `broker-container` | `TCP (Redis / BullMQ)` | Постановка завдань перевірки та `Rejudge` у чергу |
| `broker-container` | `judge-worker-container` | `TCP (Redis / BullMQ)` | Асинхронне отримання завдань воркерами перевірки |
| `judge-worker-container` | `core-api-container` | `HTTP/2 (Internal REST)` | Отримання тестів задачі та збереження вердиктів перевірки |
| `core-api-container` | `DatabaseServer` | `TCP/IP (PostgreSQL SSL)` | Читання та транзакційний запис доменних сутностей |
| `judge-worker-container` | `SandboxCluster` | `gRPC / mTLS` | Передача коду, тестів і лімітів CPU/RAM та отримання метрик запуску |
| `core-api-container` | `PlagiarismServer` | `HTTPS (REST API)` | Надсилання пакетів коду на AST-аналіз та отримання звітів плагіату |

**Безпековий аспект розгортання:** вузол `SandboxCluster` фізично відокремлений від `DatabaseServer` і не має прямого мережевого шляху до БД — до нього звертається лише `judge-worker-container` через `gRPC / mTLS`. Це ізолює недовірений код учасників від основної інфраструктури платформи.

## 4. Узгодженість з попередніми лабами

| Елемент | Де вже є | Що змінилося |
|---|---|---|
| Класи `Contest`, `Problem`, `TestCase`, `Submission`, `TestRunResult` | `lab02/lab02_classes.puml`, `glossary.md` | Інстанційовано в `lab03_objects.puml` (7 об'єктів); усі імена атрибутів, типи та значення перелічень (`ICPC`, `Individual`, `Running`, `TokenMatch`, `Rejected`, `Accepted`, `TimeLimitExceeded`) збережено без змін |
| Усі 16 класів та інтерфейс `Auditable` | `lab02/lab02_classes.puml`, `glossary.md` | Згруповано в 4 доменні компоненти (`IdentityService`, `ContestService`, `SubmissionService`, `FairnessService`) та оркестратор `JudgeOrchestrator` без втрати чи перейменування жодного класу |
| Зовнішні актори `SandboxRunner`, `PlagiarismEngine` | `lab01/lab01_usecase.puml`, `glossary.md` | Отримали власні архітектурні компоненти (`<<external>>`) з контрактами `ISandboxApi`, `IPlagiarismApi` і фізичні вузли `SandboxCluster`, `PlagiarismServer` |
| Архітектурні елементи ЛР 3 | `glossary.md` | Додано розділ 5 у `glossary.md` із реєстром компонентів, інтерфейсів, артефактів і вузлів як основу для діаграми послідовності (ЛР 6), C4-моделі (ЛР 9) та CI/CD (ЛР 11) |

## 5. Використання ШІ

**Що запитувалося в ШІ:** запропонувати знімок об'єктів за класами ЛР 2, початкову декомпозицію `CodeArena` на компоненти з інтерфейсами та топологію розгортання з ізольованою пісочницею.

**Що запропонував ШІ:** знімок об'єктів із 4 класів (без `TestCase`), 5 компонентів (де перевірка плагіату й апеляції були об'єднані з `ContestService`, а `SubmissionService` напряму синхронно викликав `SandboxRunner`) і 4 вузли розгортання (без окремої черги завдань і з прямим доступом пісочниці до БД).

**Що прийнято, змінено або відкинуто:**

| Пропозиція ШІ | Дія | Обґрунтування |
|---|---|---|
| Базовий поділ на `WebClient`, `ApiGateway`, `IdentityService`, `ContestService`, `SubmissionService` | Прийнято | Чітко відповідає доменним межам пакетів із ЛР 2 |
| Відсутність `TestCase` у діаграмі об'єктів за наявності `TestRunResult` | Додано `tc1`, `tc2 : TestCase` | За ЛР 2 кожен `TestRunResult` має обов'язкову множинність `1` до `TestCase`; додавання тестів зробило знімок логічно замкненим і дозволило перевірити `timeLimitMs` проти `timeMs` |
| Змішування апеляцій і антиплагіату в `ContestService` та синхронний виклик `SandboxRunner` | Винесено `FairnessService`, додано `JudgeQueue` та `JudgeOrchestrator` | Апеляції й аудит належать окремому пакету `Evaluation & Fairness`, а перевірка коду має бути асинхронною через чергу, щоб не блокувати API під час пікових навантажень раунду |
| Пряме з'єднання `SandboxCluster` із `DatabaseServer` | Відкинуто | Порушення безпеки: ізольований контейнер із недовіреним кодом учасників не повинен мати доступу до БД; взаємодію обмежено каналом `judge-worker-container` — `SandboxCluster` (`gRPC / mTLS`) |

## 6. Висновки

Для платформи `CodeArena` побудовано три взаємоузгоджені структурні діаграми: знімок перевірки розв'язку на 5 класах (7 об'єктах із перевіреними доменними інваріантами), компонентну архітектуру з 9 компонентів (7 внутрішніх + 2 зовнішні) із ball-and-socket інтерфейсами та діаграму розгортання на 6 вузлах із вкладеними Docker-контейнерами, артефактами й протоколами. Усі 16 класів і `Auditable` з ЛР 2 та обидві зовнішні системи з ЛР 1 повністю охоплені моделями і зафіксовані в `glossary.md`.

**Оцінка комунікативної цінності трьох діаграм для різних аудиторій:**
- **Для замовника (стейкхолдера)** найзрозумілішою є **діаграма компонентів**, оскільки вона показує систему на рівні бізнес-можливостей («керування контестами», «перевірка розв'язків», «антиплагіат і чесність») та чітких меж інтеграції із зовнішніми сервісами без перевантаження технічними деталями класів чи мережевих портів. Якщо замовнику потрібно проілюструвати конкретний бізнес-кейс (наприклад, чому сабміт відхилено за часом), добре доповнює її **діаграма об'єктів** із живими даними.
- **Для нового розробника** найвищу практичну цінність на старті має поєднання **діаграми компонентів** (щоб зрозуміти межі сервісів і контракти `I*Api`, у які треба вносити зміни) та **діаграми розгортання** (щоб одразу побачити, які Docker-контейнери, черги, БД і мережеві протоколи потрібно підняти локально та де проходить межа ізоляції `SandboxCluster`). Як єдина «точка входу» для обох аудиторій найкраще працює саме **діаграма компонентів**, бо вона поєднує зрозумілі бізнес-межі для замовника з чіткими програмними контрактами для розробника.
