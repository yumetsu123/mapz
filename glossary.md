# Словник моделі предметної області (`CodeArena`)

Єдиний реєстр ідентифікаторів (PascalCase для акторів, класів, інтерфейсів, перелічень, станів, компонентів, модулів і вузлів; camelCase для атрибутів і операцій) для забезпечення узгодженості моделей у ЛР 1–11.

## 1. Актори (зафіксовано в ЛР 1)

| Ідентифікатор | Українська назва | Тип | Базовий актор | Роль у системі |
|---|---|---|---|---|
| `Guest` | Гість | Користувач | — | Перегляд публічних контестів, архіву задач і відкритої таблиці результатів; реєстрація або вхід у систему (`UC01`–`UC03`) |
| `User` | Користувач | Користувач | `Guest` | Керування власним профілем та реєстрація на контест, у тому числі з формуванням команди (`UC04`–`UC06`) |
| `Participant` | Учасник | Користувач | `User` | Подача розв'язків, перегляд вердиктів і протоколів тестів, подача апеляцій та обмін уточненнями (`UC07`–`UC12`) |
| `ProblemSetter` | Автор задач / Жюрі | Користувач | `User` | Створення й публікація контестів, додавання задач із тестами й лімітами, оновлення тестів/чекера, відповіді на уточнення, розгляд технічних апеляцій та запуск перетестування (`UC12`–`UC17`) |
| `Moderator` | Модератор | Користувач | `User` | Перевірка звітів антиплагіату, дискваліфікація розв'язків або учасників, розгляд апеляцій щодо плагіату чи дискваліфікації (`UC16`, `UC18`–`UC19`) |
| `SandboxRunner` | Ізольована пісочниця | Зовнішня система | — | Компіляція та ізольований запуск коду учасників на тестових наборах із контролем CPU/RAM (`UC09`) |
| `PlagiarismEngine` | Сервіс антиплагіату | Зовнішня система | — | Автоматичний аналіз схожості вихідного коду розв'язків і формування звітів (`UC18`) |

## 2. Класи та інтерфейси (довідник моделі з ЛР 2, `lab02/lab02_classes.puml`)

| Сутність | Тип | Українська назва | Атрибути | Операції |
|---|---|---|---|---|
| `User` | Клас | Користувач | `# id: String`, `# username: String`, `# email: String`, `# passwordHash: String` | `+ authenticate(password: String): boolean`, `+ updateProfile(username: String, email: String): void`, `+ getOrCreateParticipant(): Participant` |
| `ProblemSetter` | Клас (`<\|-- User`) | Автор задач / Жюрі | `- organization: String`, `- defaultTimeLimitMs: int`, `- isVerifiedJury: boolean` | `+ createContest(title: String, startTime: DateTime, endTime: DateTime): Contest`, `+ updateProblemTests(problem: Problem, testCases: List<TestCase>): void`, `+ triggerRejudge(problem: Problem): void`, `+ answerClarification(clarification: Clarification, answer: String, isPublic: boolean): void`, `+ reviewAppeal(appeal: Appeal, approved: boolean, comment: String): AuditLogEntry` |
| `Moderator` | Клас (`<\|-- User`) | Модератор | `- similarityThreshold: double`, `- isActiveReviewer: boolean`, `- appointedAt: DateTime` | `+ inspectPlagiarismReport(report: PlagiarismReport, confirmed: boolean): void`, `+ disqualifySubmission(submission: Submission, reason: String): AuditLogEntry`, `+ disqualifyCompetitor(entry: ScoreboardEntry, reason: String): AuditLogEntry`, `+ reviewAppeal(appeal: Appeal, approved: boolean, comment: String): AuditLogEntry` |
| `Competitor` | Абстрактний клас | Конкурсант | `# id: String`, `# displayName: String`, `# rating: int` | `+ getDisplayName(): String`, `+ isEligibleForContest(contest: Contest): boolean`, `+ registerForContest(contest: Contest): ScoreboardEntry` |
| `Participant` | Клас (`<\|-- Competitor`) | Учасник | `- handle: String`, `- solvedCount: int`, `- isBanned: boolean` | `+ submitSolution(problem: Problem, sourceCode: String, language: String): Submission`, `+ createAppeal(submission: Submission, reason: String): Appeal`, `+ askClarification(contest: Contest, question: String, problem: Problem): Clarification`, `+ isEligibleForContest(contest: Contest): boolean` |
| `Team` | Клас (`<\|-- Competitor`) | Команда | `- createdAt: DateTime`, `- maxMembers: int`, `- isLocked: boolean` | `+ addMember(participant: Participant): boolean`, `+ removeMember(participant: Participant): boolean`, `+ assignCaptain(participant: Participant): void`, `+ isEligibleForContest(contest: Contest): boolean` |
| `Contest` | Клас | Контест | `- id: String`, `- title: String`, `- startTime: DateTime`, `- endTime: DateTime`, `- freezeTime: DateTime`, `- scoringFormat: ScoringFormat`, `- participationType: ParticipationType`, `- allowedLanguages: List<String>`, `- maxSubmissionSizeKb: int` *(1..64, ЛР 7)*, `- status: ContestStatus` | `+ addProblem(problem: Problem): void`, `+ publish(): boolean`, `+ isWithinWindow(timestamp: DateTime): boolean`, `+ isLanguageAllowed(language: String): boolean`, `+ freezeScoreboard(): void`, `+ unfreezeScoreboard(): void` |
| `Problem` | Клас | Задача | `- id: String`, `- code: String`, `- title: String`, `- statement: String`, `- timeLimitMs: int`, `- memoryLimitMb: int`, `- checkerType: CheckerType`, `- referenceSolution: String` | `+ validateLimits(): boolean`, `+ addTestCase(testCase: TestCase): void`, `+ updateChecker(checkerType: CheckerType): void`, `+ verifyReferenceSolution(): boolean` |
| `TestCase` | Клас | Тестовий набір | `- id: String`, `- orderIndex: int`, `- inputData: String`, `- expectedOutput: String`, `- isSample: boolean` | `+ validateFormat(): boolean`, `+ getWeight(): int` |
| `ScoreboardEntry` | Клас (`<\|.. Auditable`) | Рядок турнірної таблиці | `- id: String`, `- rank: int`, `- solvedCount: int`, `- totalPenalty: int`, `- totalScore: double`, `- isFrozenView: boolean`, `- isDisqualified: boolean` | `+ recalculate(submissions: List<Submission>, format: ScoringFormat): void`, `+ excludeSubmission(submissionId: String): void`, `+ markDisqualified(): void`, `+ toPublicRow(): String`, `+ getEntityId(): String`, `+ getAuditSummary(): String`, `- calculatePenalty(submittedAt: DateTime, contestStart: DateTime): int` |
| `Auditable` | Інтерфейс | Аудитована сутність | — | `+ getEntityId(): String`, `+ getAuditSummary(): String` |
| `Submission` | Клас (`<\|.. Auditable`) | Розв'язок (сабміт) | `- id: String`, `- sourceCode: String`, `- language: String`, `- submittedAt: DateTime`, `- status: SubmissionStatus`, `- executionTimeMs: int`, `- memoryUsedMb: int`, `- compilerLog: String` *(уточнення ЛР 7–8 для ЛР 11: `/codeSizeKb: int`, `savedSubstate: SubmissionStatus [0..1]`, `suspendCount: int`)* | `+ validateConstraints(maxSizeKb: int, allowedLanguages: List<String>): boolean`, `+ startEvaluation(): void`, `+ applyVerdict(status: SubmissionStatus, timeMs: int, memoryMb: int): void`, `+ markForRejudge(): void`, `+ disqualify(reason: String): void`, `+ getEntityId(): String`, `+ getAuditSummary(): String` *(уточнення ЛР 5–6 для ЛР 11: `getStatus(): SubmissionStatus`, `compilationSucceeded()`, `testExecuted()`, `checkPassed()`, `reportResourceUsage()`, `suspendEvaluation()`, `resumeEvaluation()`, `archive()`)* |
| `TestRunResult` | Клас | Результат прогону тесту | `- id: String`, `- passed: boolean`, `- verdictCode: VerdictCode`, `- timeMs: int`, `- memoryMb: int` | `+ isWithinLimits(timeLimitMs: int, memoryLimitMb: int): boolean`, `+ getSummary(): String` |
| `Appeal` | Клас (`<\|.. Auditable`) | Апеляція | `- id: String`, `- reason: String`, `- status: AppealStatus`, `- resolutionComment: String`, `- createdAt: DateTime` | `+ approve(comment: String): void`, `+ reject(comment: String): void`, `+ requiresRejudge(): boolean`, `+ getEntityId(): String`, `+ getAuditSummary(): String` |
| `Clarification` | Клас | Уточнення | `- id: String`, `- question: String`, `- answer: String`, `- isPublic: boolean`, `- createdAt: DateTime` | `+ publishAnswer(answer: String, isPublic: boolean): void`, `+ isAnswered(): boolean` |
| `PlagiarismReport` | Клас (`<\|.. Auditable`) | Звіт антиплагіату | `- id: String`, `- similarityScore: double`, `- diffSummary: String`, `- status: ReportStatus`, `- generatedAt: DateTime` | `+ markCleared(comment: String): void`, `+ confirmViolation(comment: String): void`, `+ exceedsThreshold(threshold: double): boolean`, `+ getEntityId(): String`, `+ getAuditSummary(): String` |
| `AuditLogEntry` | Клас | Запис аудит-логу | `- id: String`, `- action: String`, `- reason: String`, `- createdAt: DateTime` | `+ formatEntry(): String`, `+ matchesEntity(entityId: String): boolean` |
| `SandboxRun` *(тимчасовий, ЛР 6)* | Допоміжний об'єкт | Контекст запуску тесту | `submissionId`, `testCase` *(живе в межах 1 ітерації прогону)* | `<<create>>(submissionId, testCase)`, `<<destroy>>` *(виділено в ЛР 6 для ізоляції прогону одного тесту)* |

## 3. Перелічення та стани (зафіксовано в ЛР 2, уточнено в ЛР 5 і ЛР 7)

Перелічення використовуються як типізовані значення атрибутів у `lab02/lab02_classes.puml` і винесені зі схеми до словника для збереження читабельності діаграми.

| Перелічення | Значення | Застосування |
|---|---|---|
| `ContestStatus` | `Draft`, `Scheduled`, `Running`, `Frozen`, `Finished` | Життєвий цикл `Contest` (ЛР 2, ЛР 7–8) |
| `ScoringFormat` | `ICPC`, `IOI` | Формат підрахунку балів у `Contest` та `ScoreboardEntry` |
| `ParticipationType` | `Individual`, `Team` | Формат участі в `Contest` (`UC13`) |
| `CheckerType` | `ExactMatch`, `TokenMatch`, `FloatTolerance`, `CustomScript` | Тип чекера для перевірки виводу в `Problem` (`UC13`, `UC15`) |
| `SubmissionStatus` | `Queued`, `Compiling`, `RunningTests`, `CheckingOutput`, `Suspended`, `Accepted`, `Rejected`, `Rejudging`, `Disqualified` | Життєвий цикл `Submission` (`lab05/lab05_state.puml`, `lab07/lab07_spec_z.txt`, `lab08/lab08_dynamic.als`, `lab10/lab10_state_numbered.puml`) |
| `VerdictCode` | `Accepted`, `WrongAnswer`, `TimeLimitExceeded`, `MemoryLimitExceeded`, `RuntimeError`, `CompilationError` | Код результату прогону окремого тесту в `TestRunResult` (`UC07`) |
| `AppealStatus` | `Open`, `Approved`, `Rejected` *(у Z/VDM-SL/Alloy ЛР 7–8: `AppealOpen`, `AppealApproved`, `AppealRejected`)* | Статуси розгляду `Appeal` |
| `ReportStatus` | `Pending`, `Cleared`, `Confirmed` | Статуси перевірки `PlagiarismReport` |

## 4. Ключові варіанти використання (зафіксовано в ЛР 1)

* `UC01`–`UC03`: публічний перегляд і перехід `Guest` → `User`.
* `UC04`–`UC06`: керування профілем і реєстрація на контест (опційно — формування `Team`).
* `UC07`–`UC12`: основний цикл участі (`Submission`, `TestRunResult`, `Appeal`, `Clarification`).
* `UC13`–`UC17`: підготовка й супроводження контесту, оновлення тестів, розгляд апеляцій (`Appeal`) та перетестування (`Rejudge`).
* `UC18`–`UC19`: антиплагіат (`PlagiarismReport`), аудит-лог (`AuditLogEntry`) і дискваліфікація.

## 5. Компоненти, контейнери C4 та вузли розгортання (ЛР 3, уточнено в ЛР 9)

| Контейнер / Модуль (ЛР 9) | Відповідник у ЛР 3 | Охоплені класи ЛР 2 | Артефакт / технологія |
|---|---|---|---|
| `WebClient` | `WebClient` | UI для всіх ролей ЛР 1 | React, TypeScript, SPA (`codearena-spa.js`, Nginx) |
| `Core API` → `FairnessModule` (`I = 1,00`) | `FairnessService` | `Appeal`, `PlagiarismReport`, `AuditLogEntry` | TypeScript-модуль у `core-api-container` |
| `Core API` → `SubmissionModule` (`I = 0,75`) | `SubmissionService` | `Submission`, `TestRunResult` | TypeScript-модуль у `core-api-container` |
| `Core API` → `ContestModule` (`I = 0,50`) | `ContestService` | `Contest`, `Problem`, `TestCase`, `ScoreboardEntry`, `Clarification` | TypeScript-модуль у `core-api-container` |
| `Core API` → `IdentityModule` (`I = 0,25`) | `IdentityService` | `User`, `ProblemSetter`, `Moderator`, `Competitor`, `Participant`, `Team` | TypeScript-модуль у `core-api-container` |
| `Core API` → `SharedKernel` (`I = 0,00`) | *(новий, ЛР 9)* | `Auditable`, перелічення статусів, ідентифікатори | TypeScript-модуль у `core-api-container` |
| `JudgeWorker` | `JudgeOrchestrator` | Оркестрація `Submission`, `TestCase`, `TestRunResult`, `SandboxRun` | Node.js 22, TypeScript (`judge-worker-container`) |
| `JudgeQueue` | `JudgeQueue` | Асинхронна черга перевірки (`Queued` / `Rejudging`) та кеш таблиці | Redis 7, BullMQ (`broker-container`) |
| `MainDatabase` | `MainDatabase` | Персистентне сховище всіх 16 класів ЛР 2 (окремі схеми на модуль) | PostgreSQL 16 (`DatabaseServer`) |
| `SandboxRunner` (`<<external>>`) | `SandboxRunner` | Зовнішня ізольована система компіляції та запуску тестів (`UC09`) | Docker / nsjail (`SandboxCluster`, `gRPC / mTLS`) |
| `PlagiarismEngine` (`<<external>>`) | `PlagiarismEngine` | Зовнішня система AST-аналізу схожості коду (`UC18`) | REST API (`PlagiarismServer`, `HTTPS`) |

## 6. Формальні константи, інваріанти та обмеження верифікації (ЛР 7–8)

* `MAX_CODE_SIZE_KB = 64` — верхня межа розміру вихідного коду `Submission` та ліміту `Contest.maxSubmissionSizeKb` (для Alloy 6 потребує `8 Int`, діапазон `-128..127`).
* `MAX_SUSPENDS = 3` (зафіксовано в ЛР 8/10) — гранична кількість тимчасових призупинень `Suspended`, після якої BPMN-процес виконує ескалацію адміністратору (`BoundedSuspensions`).
* Уточнена формула охоронної умови `[withinLimits]` (ЛР 10): `timeMs <= problem.timeLimitMs && memoryMb <= problem.memoryLimitMb` (нестрогі нерівності — рівність ліміту вважається допустимою).

## 7. Архітектурні рішення, метрики та база тестування (ЛР 9–10)

* **ADR-001:** обрано модульний моноліт `Core API` з окремим асинхронним `JudgeWorker` та ізольованим `SandboxRunner`.
* **Метрики складності (ЛР 9):** діаграма діяльності ЛР 4 — `V(G) = 6 / 7`; розгорнута діаграма станів `Submission` ЛР 5 — `V(G) = 15`.
* **Тестова специфікація (ЛР 10):** 24 тест-кейси (`lab10/lab10_test_cases.csv`) для `Submission` (15 тестових послідовностей базових шляхів, 3 граничні значення, 5 негативних тестів прихованих шляхів, 1 тест внутрішнього переходу `I1`) + 6 сценарних Gherkin-тестів (`С-01`–`С-06`) для BPMN-процесу (`lab10/lab10_process.bpmn`) як готова основа для автоматизованих тестів у ЛР 11.
