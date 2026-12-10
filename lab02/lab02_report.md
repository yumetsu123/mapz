# Лабораторна робота №2. Побудова діаграми класів предметної області

**Студент:** Грицай Іван Вікторович, ІПЗ-23-5 · **Предметна область:** Платформа для змагань з програмування (`CodeArena`, див. [lab01](../lab01/lab01_report.md))

## 1. Мета

Спроєктувати узгоджену UML-діаграму класів предметної області `CodeArena` із повною деталізацією атрибутів, операцій, модифікаторів видимості та всіх базових типів відношень (асоціація, агрегація, композиція, узагальнення, реалізація інтерфейсу), яка слугуватиме довідником ідентифікаторів для всіх наступних лабораторних робіт курсу.

## 2. Вихідні дані

Основою для виділення класів, атрибутів і операцій є артефакти Лабораторної роботи №1:
- діаграма варіантів використання [lab01_usecase.puml](../lab01/lab01_usecase.puml) (`UC01`–`UC19` та 7 акторів);
- текстові специфікації ключових сценаріїв `UC07`, `UC13` та `UC18` з [lab01_report.md](../lab01/lab01_report.md);
- початкова пара класів `Contest` і `Problem` із тестової діаграми [lab01_test_classes.puml](../lab01/lab01_test_classes.puml);
- словник термінів [glossary.md](../glossary.md).

## 3. Виконання

### 3.1. Перелік класів та інтерфейсу

Для повного покриття функціональних вимог `CodeArena` виділено **16 класів** (у тому числі абстрактний клас `Competitor`) та **1 інтерфейс** (`Auditable`), згруповані у **3 пакети**. Повні набори значень **8 перелічень** (`ContestStatus`, `ScoringFormat`, `ParticipationType`, `CheckerType`, `SubmissionStatus`, `VerdictCode`, `AppealStatus`, `ReportStatus`) використовуються як типізовані атрибути й зафіксовані в розділі 3 [glossary.md](../glossary.md), щоб зберегти компактність і читабельність діаграми. Кожен клас має щонайменше 3 атрибути з видимістю (`-` або `#`) і типами та щонайменше 2 операції з типами параметрів і результатом.

| Сутність | Тип | Пакет | Призначення у системі |
|---|---|---|---|
| `User` | Клас | Users & Competitors | Зареєстрований обліковий запис користувача: автентифікація, керування профілем і перехід до профілю учасника (`Participant`) |
| `ProblemSetter` | Клас (`<\|-- User`) | Users & Competitors | Автор задач / Жюрі: створення й публікація контестів, оновлення тестів/чекера, запуск `Rejudge`, відповіді на уточнення та розгляд технічних апеляцій із фіксацією в аудит-лозі |
| `Moderator` | Клас (`<\|-- User`) | Users & Competitors | Модератор чесності: перевірка звітів антиплагіату за порогом схожості, дискваліфікація розв'язку або конкурсанта та розгляд апеляцій щодо плагіату з фіксацією в аудит-лозі |
| `Competitor` | Абстрактний клас | Users & Competitors | Абстрактний конкурсант рейтингу (`id`, `displayName`, `rating`), що інкапсулює спільну логіку реєстрації на контест для окремих учасників і команд |
| `Participant` | Клас (`<\|-- Competitor`) | Users & Competitors | Профіль учасника змагань (пов'язаний із `User` асоціацією): подача розв'язків, апеляції, запитання жюрі |
| `Team` | Клас (`<\|-- Competitor`) | Users & Competitors | Команда з 1–3 учасників і капітаном, сформована під конкретний командний контест (`Contest`) |
| `Contest` | Клас | Contests & Problems | Алгоритмічний контест із часовим вікном, моментом заморозки, форматом скорингу (`ScoringFormat`), типом участі (`ParticipationType`), дозволеними мовами й лімітом розміру коду |
| `Problem` | Клас | Contests & Problems | Задача з умовою, лімітами часу/пам'яті, типом чекера (`CheckerType`), еталонним розв'язком (`referenceSolution`) та тестовими наборами |
| `TestCase` | Клас | Contests & Problems | Окрема пара вхідних даних та очікуваного виводу конкретної задачі |
| `ScoreboardEntry` | Клас (`<\|.. Auditable`) | Contests & Problems | Рядок турнірної таблиці для одного `Competitor` у конкретному `Contest` (ранг, штрафи, бали, заморозка, прапорець дискваліфікації в раунді) із підтримкою аудиту |
| `Auditable` | Інтерфейс | Evaluation & Fairness | Контракт для чотирьох непов'язаних спадкуванням сутностей (`ScoreboardEntry`, `Submission`, `Appeal`, `PlagiarismReport`), критичні дії над якими записуються в аудит-лог |
| `Submission` | Клас (`<\|.. Auditable`) | Evaluation & Fairness | Надісланий вихідний код розв'язку, його статус перевірки, ресурси виконання та лог компілятора (`compilerLog`) |
| `TestRunResult` | Клас | Evaluation & Fairness | Протокол прогону `Submission` на одному `TestCase` із типізованим вердиктом (`VerdictCode`), часом і пам'яттю |
| `Appeal` | Клас (`<\|.. Auditable`) | Evaluation & Fairness | Оскарження вердикту або дискваліфікації з `{xor}`-розподілом рецензента між `ProblemSetter` та `Moderator` |
| `Clarification` | Клас | Evaluation & Fairness | Запитання учасника щодо правил контесту або конкретної задачі (`Problem`, `0..1`) та відповідь жюрі |
| `PlagiarismReport` | Клас (`<\|.. Auditable`) | Evaluation & Fairness | Звіт порівняння пари підозрілих розв'язків із коефіцієнтом схожості, diff та статусом перевірки |
| `AuditLogEntry` | Клас | Evaluation & Fairness | Незмінний запис аудит-логу про критичну дію (дискваліфікація розв'язку чи учасника, рішення по апеляції) з посиланням на `Auditable`-сутність та ініціатора |

### 3.2. Діаграма класів предметної області

Файл: [lab02_classes.puml](lab02_classes.puml)

```plantuml
@startuml
skinparam linetype polyline
skinparam nodesep 60
skinparam ranksep 80
hide empty members
skinparam classAttributeIconSize 0
skinparam packageStyle rectangle

package "Users & Competitors" {
  class User {
    # id: String
    # username: String
    # email: String
    # passwordHash: String
    + authenticate(password: String): boolean
    + updateProfile(username: String, email: String): void
    + getOrCreateParticipant(): Participant
  }

  class ProblemSetter {
    - organization: String
    - defaultTimeLimitMs: int
    - isVerifiedJury: boolean
    + createContest(title: String, startTime: DateTime, endTime: DateTime): Contest
    + updateProblemTests(problem: Problem, testCases: List<TestCase>): void
    + triggerRejudge(problem: Problem): void
    + answerClarification(clarification: Clarification, answer: String, isPublic: boolean): void
    + reviewAppeal(appeal: Appeal, approved: boolean, comment: String): AuditLogEntry
  }

  class Moderator {
    - similarityThreshold: double
    - isActiveReviewer: boolean
    - appointedAt: DateTime
    + inspectPlagiarismReport(report: PlagiarismReport, confirmed: boolean): void
    + disqualifySubmission(submission: Submission, reason: String): AuditLogEntry
    + disqualifyCompetitor(entry: ScoreboardEntry, reason: String): AuditLogEntry
    + reviewAppeal(appeal: Appeal, approved: boolean, comment: String): AuditLogEntry
  }

  abstract class Competitor {
    # id: String
    # displayName: String
    # rating: int
    + getDisplayName(): String
    + isEligibleForContest(contest: Contest): boolean
    + registerForContest(contest: Contest): ScoreboardEntry
  }

  class Participant {
    - handle: String
    - solvedCount: int
    - isBanned: boolean
    + submitSolution(problem: Problem, sourceCode: String, language: String): Submission
    + createAppeal(submission: Submission, reason: String): Appeal
    + askClarification(contest: Contest, question: String, problem: Problem): Clarification
    + isEligibleForContest(contest: Contest): boolean
  }

  class Team {
    - createdAt: DateTime
    - maxMembers: int
    - isLocked: boolean
    + addMember(participant: Participant): boolean
    + removeMember(participant: Participant): boolean
    + assignCaptain(participant: Participant): void
    + isEligibleForContest(contest: Contest): boolean
  }
}

package "Contests & Problems" {
  class Contest {
    - id: String
    - title: String
    - startTime: DateTime
    - endTime: DateTime
    - freezeTime: DateTime
    - scoringFormat: ScoringFormat
    - participationType: ParticipationType
    - allowedLanguages: List<String>
    - maxSubmissionSizeKb: int
    - status: ContestStatus
    + addProblem(problem: Problem): void
    + publish(): boolean
    + isWithinWindow(timestamp: DateTime): boolean
    + isLanguageAllowed(language: String): boolean
    + freezeScoreboard(): void
    + unfreezeScoreboard(): void
  }

  class Problem {
    - id: String
    - code: String
    - title: String
    - statement: String
    - timeLimitMs: int
    - memoryLimitMb: int
    - checkerType: CheckerType
    - referenceSolution: String
    + validateLimits(): boolean
    + addTestCase(testCase: TestCase): void
    + updateChecker(checkerType: CheckerType): void
    + verifyReferenceSolution(): boolean
  }

  class TestCase {
    - id: String
    - orderIndex: int
    - inputData: String
    - expectedOutput: String
    - isSample: boolean
    + validateFormat(): boolean
    + getWeight(): int
  }

  class ScoreboardEntry {
    - id: String
    - rank: int
    - solvedCount: int
    - totalPenalty: int
    - totalScore: double
    - isFrozenView: boolean
    - isDisqualified: boolean
    + recalculate(submissions: List<Submission>, format: ScoringFormat): void
    + excludeSubmission(submissionId: String): void
    + markDisqualified(): void
    + toPublicRow(): String
    + getEntityId(): String
    + getAuditSummary(): String
    - calculatePenalty(submittedAt: DateTime, contestStart: DateTime): int
  }
}

package "Evaluation & Fairness" {
  interface Auditable {
    + getEntityId(): String
    + getAuditSummary(): String
  }

  class Submission {
    - id: String
    - sourceCode: String
    - language: String
    - submittedAt: DateTime
    - status: SubmissionStatus
    - executionTimeMs: int
    - memoryUsedMb: int
    - compilerLog: String
    + validateConstraints(maxSizeKb: int, allowedLanguages: List<String>): boolean
    + startEvaluation(): void
    + applyVerdict(status: SubmissionStatus, timeMs: int, memoryMb: int): void
    + markForRejudge(): void
    + disqualify(reason: String): void
    + getEntityId(): String
    + getAuditSummary(): String
  }

  class TestRunResult {
    - id: String
    - passed: boolean
    - verdictCode: VerdictCode
    - timeMs: int
    - memoryMb: int
    + isWithinLimits(timeLimitMs: int, memoryLimitMb: int): boolean
    + getSummary(): String
  }

  class Appeal {
    - id: String
    - reason: String
    - status: AppealStatus
    - resolutionComment: String
    - createdAt: DateTime
    + approve(comment: String): void
    + reject(comment: String): void
    + requiresRejudge(): boolean
    + getEntityId(): String
    + getAuditSummary(): String
  }

  class Clarification {
    - id: String
    - question: String
    - answer: String
    - isPublic: boolean
    - createdAt: DateTime
    + publishAnswer(answer: String, isPublic: boolean): void
    + isAnswered(): boolean
  }

  class PlagiarismReport {
    - id: String
    - similarityScore: double
    - diffSummary: String
    - status: ReportStatus
    - generatedAt: DateTime
    + markCleared(comment: String): void
    + confirmViolation(comment: String): void
    + exceedsThreshold(threshold: double): boolean
    + getEntityId(): String
    + getAuditSummary(): String
  }

  class AuditLogEntry {
    - id: String
    - action: String
    - reason: String
    - createdAt: DateTime
    + formatEntry(): String
    + matchesEntity(entityId: String): boolean
  }
}

' Перелічення (ContestStatus, ScoringFormat, ParticipationType, CheckerType,
' SubmissionStatus, VerdictCode, AppealStatus, ReportStatus) використовуються
' як типи атрибутів; повні набори значень — у glossary.md, розділ 3.

' Узагальнення (Generalization)
User <|-- ProblemSetter
User <|-- Moderator
Competitor <|-- Participant
Competitor <|-- Team

' Реалізація інтерфейсу (Realization)
Auditable <|.. ScoreboardEntry
Auditable <|.. Submission
Auditable <|.. Appeal
Auditable <|.. PlagiarismReport

' Агрегація (Aggregation)
Team "0..*" o-- "1..3" Participant : включає
Contest "0..*" o-- "0..*" Problem : містить

' Композиція (Composition)
Problem "1" *-- "0..*" TestCase : складається з
Submission "1" *-- "0..*" TestRunResult : складається з
Contest "1" *-- "0..*" ScoreboardEntry : містить рядки

' Асоціації (Association)
User "1" -- "0..1" Participant : виступає як
User "1" -- "0..*" AuditLogEntry : ініціює дію
AuditLogEntry "0..*" --> "1" Auditable : фіксує подію

Contest "1" -- "0..*" Team : зареєстрована на
Team "0..*" --> "1" Participant : капітан

ProblemSetter "1" -- "0..*" Contest : створює
ProblemSetter "1" -- "0..*" Problem : розробляє
Competitor "1" -- "0..*" ScoreboardEntry : представлений у

Participant "1" -- "0..*" Submission : подає
Team "0..1" -- "0..*" Submission : подано від імені
Contest "0..1" -- "0..*" Submission : належить
Problem "1" -- "0..*" Submission : стосується
TestRunResult "0..*" --> "1" TestCase : виконується на

Participant "1" -- "0..*" Appeal : ініціює
Submission "1" -- "0..1" Appeal : оскаржується
ProblemSetter "0..1" -- "0..*" Appeal : розглядає технічні {xor}
Moderator "0..1" -- "0..*" Appeal : розглядає плагіат {xor}

note right of Appeal
  {xor} між зв'язками з ProblemSetter
  та Moderator: апеляцію розглядає
  або ProblemSetter (технічна),
  або Moderator (плагіат / дискваліфікація),
  але не обидва одночасно.
end note

Participant "1" -- "0..*" Clarification : запитує
ProblemSetter "0..1" -- "0..*" Clarification : відповідає
Contest "1" -- "0..*" Clarification : стосується
Clarification "0..*" --> "0..1" Problem : уточнює задачу

PlagiarismReport "0..*" -- "2" Submission : порівнює
Moderator "0..1" -- "0..*" PlagiarismReport : перевіряє
@enduml
```

#### Пояснення ключових проєктних рішень
- **Усунення конфлікту ролей через асоціацію `User "1" -- "0..1" Participant`:** у ЛР 1 зафіксовано, що зареєструватися на чужий контест і виступати там як `Participant` може будь-який авторизований `User`, зокрема `ProblemSetter` або `Moderator`. Оскільки одиночне спадкування унеможливило б поєднання сусідніх нащадків `User`, роль учасника винесено в асоційований профіль `Participant`, що наслідує `abstract class Competitor`.
- **Абстрактний клас `Competitor`:** `Participant` і `Team` наслідують `abstract class Competitor`, який володіє спільною операцією `+ registerForContest(contest: Contest): ScoreboardEntry` і повертає `ScoreboardEntry` саме від імені конкурсанта.
- **Типова узгодженість аудиту через інтерфейс `Auditable`:** усі операції, що повертають `AuditLogEntry` (`Moderator.disqualifySubmission`, `Moderator.disqualifyCompetitor`, `ProblemSetter.reviewAppeal`, `Moderator.reviewAppeal`), працюють виключно над класами, які реалізують `Auditable` (`Submission`, `ScoreboardEntry`, `Appeal`, а також `PlagiarismReport`). Це демонструє реалізацію інтерфейсу непов'язаними спадкуванням класами з різних пакетів.
- **Контекст команди в контесті та заміна рядкових ключів асоціаціями:** `Team` напряму пов'язана з `Contest` (`Contest "1" -- "0..*" Team`), а замість рядкових посилань `captainId` і `problemCode` використано типізовані асоціації `Team "0..*" --> "1" Participant : капітан` та `Clarification "0..*" --> "0..1" Problem : уточнює задачу`.
- **Узгодженість мінімальних множинностей зі станом `Draft`:** зв'язки `Contest "0..*" o-- "0..*" Problem` та `Problem "1" *-- "0..*" TestCase` дозволяють створювати чернетку контесту (`Draft`) до додавання задач і задачу до завантаження архіву тестів. Інваріант непорожності та проходження еталонного розв'язку (`verifyReferenceSolution()`) перевіряється всередині `Contest.publish()`.
- **Обмеження `{xor}` на обох зв'язках `Appeal`:** стереотип `{xor}` зазначено безпосередньо в підписах обох асоціацій (`ProblemSetter "0..1" -- "0..*" Appeal : розглядає технічні {xor}` та `Moderator "0..1" -- "0..*" Appeal : розглядає плагіат {xor}`) та пояснено в примітці біля `Appeal`, щоб унеможливити подвійне рецензування.
- **Компактність діаграми:** 8 перелічень (`ContestStatus`, `ScoringFormat`, `ParticipationType`, `CheckerType`, `SubmissionStatus`, `VerdictCode`, `AppealStatus`, `ReportStatus`) описано в розділі 3 `glossary.md` без окремого пакета на схемі, а для читабельності застосовано `linetype polyline` і збільшені інтервали `nodesep 60` / `ranksep 80`.
- **Зовнішні системи та події сповіщень:** `SandboxRunner` та `PlagiarismEngine` не моделюються як сутності БД (вони перейдуть у ЛР 3 та ЛР 6), а сповіщення користувачам (згадані в `UC18` ЛР 1) розглядаються як асинхронні сигнали/повідомлення на діаграмах діяльності (ЛР 4) і послідовності (ЛР 6), без виділення в окрему таблицю на доменній діаграмі класів.

### 3.3. Обґрунтування вибору агрегації, композиції та ключових асоціацій

Для кожного відношення «ціле–частина» (а також для ключових асоціацій, де важливо відокремити їх від композиції) застосовано тест життєвого циклу: *«Якщо видалити ціле, чи має сенс частині продовжувати існувати сама по собі?»*

| Відношення | Тип | Ромб біля цілого | Обґрунтування за тестом життєвого циклу |
|---|---|---|---|
| `Problem` ◆— `TestCase` | Композиція (`*--`) | `Problem` | **Ні:** тестовий набір прив'язаний до формату вводу/виводу й чекера конкретної задачі та не має самостійного сенсу без неї. При видаленні `Problem` усі його `TestCase` видаляються каскадно (множинність `0..*` дозволяє створити задачу до завантаження тестів). |
| `Submission` ◆— `TestRunResult` | Композиція (`*--`) | `Submission` | **Ні:** протокол запуску тесту (вердикт, час, пам'ять) існує виключно в контексті конкретного `Submission`. Якщо розв'язок видаляється, зберігати окремо його `TestRunResult` безглуздо. |
| `Contest` ◆— `ScoreboardEntry` | Композиція (`*--`) | `Contest` | **Ні:** рядок рейтингу (ранг, кількість задач, штрафний час, прапорець дискваліфікації в раунді) має зміст лише в межах конкретного контесту. При видаленні `Contest` усі його `ScoreboardEntry` знищуються разом із ним. |
| `Contest` ◇— `Problem` | Агрегація (`o--`) | `Contest` | **Так:** задача живе в загальному архіві платформи (`UC01`) після скасування чи видалення окремого контесту та може включатися до кількох тренувальних раундів (`0..*`). Множинність `0..*` на боці `Problem` також дозволяє існування контесту в статусі `Draft` до наповнення задачами. |
| `Team` ◇— `Participant` | Агрегація (`o--`) | `Team` | **Так:** при розформуванні або видаленні команди профілі учасників (`Participant`) продовжують існувати; один учасник може входити до різних команд у різних контестах (`0..*`) або виступати індивідуально. |
| `User` — `Participant` | Асоціація (`--`, не композиція і не спадкування) | — | Профіль учасника є роллю-делегатом користувача (`0..1`), а не структурною «частиною» облікового запису: обліковий запис `User` (наприклад, `ProblemSetter` чи `Moderator`) може працювати без профілю `Participant`, а асоціація дозволяє поєднувати службові ролі з участю в чужих контестах. |
| `Contest` — `Team` | Асоціація (`--`, не композиція) | — | Команда є зовнішнім конкурсантом (`Competitor`), зареєстрованим на подію, а не внутрішньою структурною складовою контесту (на відміну від `ScoreboardEntry`). Якщо контест скасовується в статусі `Scheduled`, сформований склад команди зберігає зміст як об'єкт участі. |

## 4. Узгодженість з попередніми лабами

### 4.1. Зміни та уточнення відносно ЛР 1

| Елемент | Де вже є | Що змінилося |
|---|---|---|
| `Contest` | `lab01_test_classes.puml`, `glossary.md` | Збережено базові атрибути й `addProblem(problem: Problem): void`; додано `freezeTime`, `scoringFormat: ScoringFormat`, `participationType: ParticipationType`, `allowedLanguages: List<String>`, `maxSubmissionSizeKb`, `status: ContestStatus` та методи `publish()`, `isWithinWindow()`, `isLanguageAllowed()`, `freezeScoreboard()`, `unfreezeScoreboard()` |
| `Problem` | `lab01_test_classes.puml`, `glossary.md` | Збережено базові атрибути й `validateLimits(): boolean`; додано `statement`, `checkerType: CheckerType`, `referenceSolution: String` та методи `addTestCase()`, `updateChecker()`, `verifyReferenceSolution()` |
| Зв'язок `Contest` — `Problem` | `lab01_test_classes.puml` | Уточнено з тестової композиції (`1` — `1..*`) на агрегацію (`Contest "0..*" o-- "0..*" Problem`), що відображає незалежність задач в архіві (`UC01`) та можливість створення контесту у статусі `Draft` до додавання задач |
| Ролі `User`, `Participant`, `ProblemSetter`, `Moderator` | `lab01_usecase.puml`, `glossary.md` | У діаграмі класів `ProblemSetter` і `Moderator` успадковують `User`, а `Participant` пов'язаний із `User` асоціацією `1` — `0..1` і наслідує `abstract class Competitor`; це дозволяє `ProblemSetter` і `Moderator` виступати учасниками в чужих контестах відповідно до `UC05` у ЛР 1 |
| Актор `Guest` | `lab01_usecase.puml`, `glossary.md` | Не виділяється в окремий збережуваний доменний клас, оскільки гість не має запису в БД; після `UC03` працює як екземпляр `User` |
| Зовнішні актори `SandboxRunner`, `PlagiarismEngine` | `lab01_usecase.puml`, `glossary.md` | Не моделюються як сутності БД; їхні результати представлені `TestRunResult` та `PlagiarismReport`, а самі сервіси перейдуть у ЛР 3 (компоненти) та ЛР 6 (послідовність) |
| Сповіщення зі специфікації `UC18` | `lab01_report.md` | Навмисно не виділені в окрему доменну сутність `Notification`, щоб не перевантажувати діаграму класів; моделюватимуться як сигнали/повідомлення на діаграмах діяльності (ЛР 4) і послідовності (ЛР 6) |
| Іменники зі специфікацій (`UC07`, `UC13`, `UC18`) | `lab01_report.md`, `glossary.md` | Додано клас `AuditLogEntry`, інтерфейс `Auditable` (для 4 класів), атрибути `Contest.allowedLanguages`, `Contest.participationType`, `Problem.referenceSolution`, `Submission.compilerLog` та 8 перелічень у розділі 3 `glossary.md` |

### 4.2. Трасованість варіантів використання ЛР 1 → класи й операції ЛР 2

| Use Case з ЛР 1 | Задіяні класи, інтерфейси та ключові операції ЛР 2 |
|---|---|
| `UC01` — Переглянути контести та архів задач | `Contest`, `Problem` |
| `UC02` — Переглянути таблицю результатів | `Contest`, `ScoreboardEntry.toPublicRow()`, `Competitor.getDisplayName()` (`Participant`, `Team`) |
| `UC03` — Зареєструватися або увійти в систему | `User.authenticate()` |
| `UC04` — Керувати власним профілем | `User.updateProfile()` |
| `UC05` — Зареєструватися на контест | `User.getOrCreateParticipant()`, `Competitor` (`isEligibleForContest()`, `registerForContest()`), `Contest`, `ScoreboardEntry` |
| `UC06` — Сформувати команду для контесту (`<<extend>>`) | `Team` (`addMember()`, `removeMember()`, `assignCaptain()`), `Participant`, `Contest` |
| `UC07` — Відправити розв'язок на перевірку | `Participant.submitSolution()`, `Contest.isWithinWindow()`, `Submission`, `ScoreboardEntry.recalculate()` |
| `UC08` — Валідувати код, мову та ліміти (`<<include>>`) | `Contest` (`isLanguageAllowed()`, `maxSubmissionSizeKb`), `Submission.validateConstraints()` |
| `UC09` — Виконати перевірку в пісочниці (`<<include>>`) | `Submission` (`startEvaluation()`, `applyVerdict()`, `compilerLog`), `TestCase`, `TestRunResult` (`verdictCode`, `isWithinLimits()`) |
| `UC10` — Переглянути вердикт і протокол тестів | `Submission`, `TestRunResult.getSummary()` |
| `UC11` — Подати апеляцію на вердикт (`<<extend>>`) | `Participant.createAppeal()`, `Appeal`, `Submission` |
| `UC12` — Обмінятися уточненнями (`Clarification`) | `Participant.askClarification()`, `ProblemSetter.answerClarification()`, `Clarification.publishAnswer()`, `Problem` |
| `UC13` — Створити та опублікувати контест | `ProblemSetter.createContest()`, `Contest` (`scoringFormat`, `participationType`, `allowedLanguages`, `addProblem()`, `publish()`, `freezeScoreboard()`, `unfreezeScoreboard()`) |
| `UC14` — Додати задачі з тестами та лімітами (`<<include>>`) | `Problem` (`validateLimits()`, `addTestCase()`, `referenceSolution`, `verifyReferenceSolution()`), `TestCase.validateFormat()` |
| `UC15` — Оновити тести або чекер задачі | `ProblemSetter.updateProblemTests()`, `Problem.updateChecker()`, `TestCase` |
| `UC16` — Розглянути апеляцію на вердикт | `ProblemSetter.reviewAppeal(): AuditLogEntry`, `Moderator.reviewAppeal(): AuditLogEntry`, `Appeal` (`approve()`, `reject()`, `Auditable`, обмеження `{xor}`), `AuditLogEntry` |
| `UC17` — Запустити перетестування (`Rejudge`, `<<extend>>`) | `ProblemSetter.triggerRejudge()`, `Submission.markForRejudge()`, `Appeal.requiresRejudge()` |
| `UC18` — Перевірити звіти антиплагіату | `Moderator` (`similarityThreshold`, `inspectPlagiarismReport()`), `PlagiarismReport` (`exceedsThreshold()`, `markCleared()`, `confirmViolation()`, `Auditable`) |
| `UC19` — Дискваліфікувати розв'язок або учасника (`<<extend>>`) | `Moderator` (`disqualifySubmission(): AuditLogEntry`, `disqualifyCompetitor(): AuditLogEntry`), `Submission.disqualify()`, `ScoreboardEntry` (`excludeSubmission()`, `markDisqualified()`, `Auditable`), `AuditLogEntry` |

## 5. Використання ШІ

**Що запитувалося в ШІ:** згенерувати чернетку діаграми класів `CodeArena` у PlantUML на основі ЛР 1, а потім провести критичний аудит узгодженості з ЛР 1, повноти іменників зі специфікацій, типізації операцій аудиту та візуальної читабельності схеми.

**Що запропонував ШІ (проміжні версії):** спершу `Participant`, `ProblemSetter` і `Moderator` як сусідні нащадки `User`, множинності `1..*` без урахування `Draft`, рядкові ключі `captainId`/`problemCode`, заглушки в `Moderator`, а також громіздкий четвертий пакет із 8 окремих блоків `enum` та окремим класом `Notification`, що перевантажувало рендер.

**Що прийнято, змінено або відкинуто:**

| Проблема в проміжних версіях | Що змінено у фінальній моделі | Обґрунтування |
|---|---|---|
| Сусіднє спадкування `User <\|-- Participant / ProblemSetter / Moderator` і `User.registerForContest(): ScoreboardEntry` | `Participant` винесено в асоціацію `User "1" -- "0..1" Participant` і зроблено нащадком `abstract class Competitor` (разом із `Team`); `registerForContest()` перенесено до `Competitor` | Знімає конфлікт із ЛР 1 (автор задач чи модератор може виступати учасником іншого раунду), а `ScoreboardEntry` створюється виключно для `Competitor` |
| Пропущено іменники з `UC13` і `UC18` та додано поля-заглушки в `Moderator` | Додано `Contest.allowedLanguages`, `Contest.participationType`, `Problem.referenceSolution`, `Submission.compilerLog`, `AuditLogEntry` та `Auditable`; прибрано `actionsLogged`, `assignedRegion`, `moderationLevel` | Повна трасованість ключових іменників зі специфікацій ЛР 1 без зайвих полів |
| `Team` не мала зв'язку з `Contest`; рядкові ключі `captainId`/`problemCode`; множинності `1..*` суперечили `Draft` | Додано `Contest "1" -- "0..*" Team`, `Team "0..*" --> "1" Participant`, `Clarification "0..*" --> "0..1" Problem`; змінено `1..*` на `0..*` для `Contest`–`Problem` і `Problem`–`TestCase` | Коректно моделює командні контести й чернетки `Draft`, замінює рядкові зовнішні ключі асоціаціями |
| `ScoreboardEntry` не реалізовував `Auditable` попри `disqualifyCompetitor(): AuditLogEntry`; `reviewAppeal` повертав `void`; `{xor}` був лише в примітці | Додано `Auditable <\|.. ScoreboardEntry`, змінено тип повернення `reviewAppeal` на `AuditLogEntry`, додано `{xor}` у підписи обох зв'язків `Appeal` | Кожна операція аудиту повертає `AuditLogEntry` для `Auditable`-сутності, а взаємовиключення рецензентів зафіксовано прямо на лініях |
| 8 окремих блоків `enum` та окремий клас `Notification` перевантажували графіку діаграми | Перелічення винесено в розділ 3 `glossary.md`, `Notification` прибрано до рівня сигналів ЛР 4/6, налаштовано `linetype polyline`, `nodesep 60`, `ranksep 80` | Значно покращено читабельність діаграми при збереженні типової строгості й повноти доменної моделі |

## 6. Висновки

Для платформи змагань з програмування `CodeArena` побудовано компактну й узгоджену UML-діаграму класів предметної області, що охоплює 16 класів (включно з абстрактним `Competitor`) та інтерфейс `Auditable` (реалізований чотирма непов'язаними спадкуванням класами з двох пакетів), згруповані у 3 пакети. У моделі застосовано всі п'ять базових типів відношень із множинностями на обох кінцях, явним обмеженням `{xor}` на обох асоціаціях `Appeal` та обґрунтуванням кожного зв'язку «ціле–частина» і ключових асоціацій.

Поетапна перевірка узгодженості з ЛР 1 дозволила усунути конфлікт ролей через асоціацію `User`–`Participant`, забезпечити типізований аудит через `Auditable` (у тому числі для `ScoreboardEntry`), скоригувати множинності під стан `Draft` та оптимізувати масштаб схеми за рахунок винесення перелічень у `glossary.md`. Оновлений `glossary.md` і `lab02/lab02_classes.puml` формують єдиний довідник ідентифікаторів для ЛР 3–11.
