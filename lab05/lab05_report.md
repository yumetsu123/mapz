# Лабораторна робота №5. Побудова діаграми станів об'єкта

**Студент:** Грицай Іван Вікторович, ІПЗ-23-5 · **Предметна область:** Платформа для змагань з програмування (`CodeArena`, див. [lab01](../lab01/lab01_report.md))

## 1. Мета

Побудувати UML-діаграму станів (State Machine Diagram) для ключового доменного класу платформи `CodeArena` — `Submission` — із використанням простих і складених станів, псевдостану неглибокої історії, дій входу/виходу (`entry`/`exit`), внутрішнього переходу, охоронних умов та кінцевого псевдостану, перевірити однозначність переходів на тестових послідовностях подій та узгодити події діаграми з методами класу `Submission` із Лабораторної роботи №2.

## 2. Вихідні дані та обґрунтування вибору класу

Для моделювання життєвого циклу обрано клас **`Submission`** із діаграми класів [lab02_classes.puml](../lab02/lab02_classes.puml) (пакет `Evaluation & Fairness`).

**Чому саме `Submission`:**
- це центральна динамічна сутність `CodeArena`, стан якої змінюється під впливом подій одразу з кількох незалежних джерел: черги `JudgeQueue` (ЛР 3), зовнішньої пісочниці `SandboxRunner` (`UC09`), автора задач `ProblemSetter` (`UC15`–`UC17`), модератора `Moderator` (`UC18`–`UC19`) та завершення контесту `Contest`;
- на відміну від сутностей із простим 2–3-станним життєвим циклом (`Clarification`, `Appeal`, `PlagiarismReport`), `Submission` має типізоване перелічення `SubmissionStatus` із 8 базових статусів (закладених у [glossary.md](../glossary.md) ще в ЛР 2), природний складений стан `Evaluating`, можливість тимчасового призупинення перевірки зі збереженням етапу (`Suspended` → `Evaluating[H]`), цикл перетестування (`Rejudging`) та суворі бізнес-заборони на певні переходи;
- діаграма станів `Submission` напряму доповнює діаграму діяльності `UC07` (ЛР 4) і слугуватиме основою для перевірки інваріантів станів у формальних специфікаціях (ЛР 7–8) та кодогенерації (ЛР 11).

## 3. Виконання

### 3.1. Відбір станів і подій

| Атрибут, метод або бізнес-правило `Submission` | Що з нього випливає в діаграмі станів |
|---|---|
| `status: SubmissionStatus` (`Queued`, `Compiling`, `RunningTests`, `CheckingOutput`, `Accepted`, `Rejected`, `Rejudging`, `Disqualified`) | Базова множина станів життєвого циклу `Submission` |
| `validateConstraints(...)` (ЛР 2) та `UC08` (ЛР 1, ЛР 4) | Передумова створення об'єкта: до `[*]` → `Queued` потрапляють лише валідні розв'язки |
| `startEvaluation()` та специфікація `UC09` (ЛР 1, ЛР 4) | Вхід у складений стан `Evaluating` із трьома послідовними підстанами: `Compiling` → `RunningTests` → `CheckingOutput` |
| `executionTimeMs`, `memoryUsedMb` та збір телеметрії пісочниці під час прогону | Внутрішній перехід `reportResourceUsage(timeMs, memMb) / recordPeakMetrics()` у стані `RunningTests` без перезапуску таймера (`entry`/`exit`) |
| Інфраструктурне правило відмовостійкості `SandboxCluster` (ЛР 3): воркер може тимчасово втратити ресурс на будь-якому етапі `Evaluating` і відновити перевірку з контрольної точки | Стан `Suspended` із переходом із межі `Evaluating` (`suspendEvaluation() [sandboxUnavailable]`) та поверненням через псевдостан неглибокої історії `Evaluating[H]` (`resumeEvaluation() [workerAvailable]`) |
| `applyVerdict(status, timeMs, memoryMb)` | Вихід із підстанів `Evaluating` у вердиктові стани `Accepted` або `Rejected` із взаємовиключними охоронними умовами |
| `markForRejudge()` та `UC15`–`UC17` | Перехід із `Accepted`, `Rejected` або `Disqualified` у `Rejudging`, звідки `startEvaluation()` запускає повну перевірку спочатку (`Evaluating` → `[*]`) |
| `disqualify(reason)` та `UC18`–`UC19` | Перехід із `Accepted` або `Rejected` у `Disqualified` за підтвердженим порушенням `[violationConfirmed]` |
| Завершення раунду `Contest [Finished]` | Перехід `archive() [contestFinished]` до кінцевого псевдостану `[*]` |
| Бізнес-правила цілісності (див. розділ 3.5) | Навмисна структурна відсутність переходів `Queued`/`Compiling` → `Accepted`, `Evaluating` → `Rejudging` та прямого `Disqualified` → `Accepted` |

### 3.2. Діаграма станів об'єкта `Submission`

Файл: [lab05_state.puml](lab05_state.puml)

```plantuml
@startuml
hide empty description

[*] --> Queued

state Queued
Queued : entry / enqueueToJudgeQueue()
Queued : exit / dequeueFromJudgeQueue()

Queued --> Evaluating : startEvaluation()

state Evaluating {
  [*] --> Compiling

  state Compiling
  Compiling : entry / allocateSandboxContainer()
  Compiling : exit / saveCompilerLog()

  state RunningTests
  RunningTests : entry / startTestTimer()
  RunningTests : exit / stopTestTimer()
  RunningTests : reportResourceUsage(timeMs, memMb) / recordPeakMetrics()

  state CheckingOutput

  Compiling --> RunningTests : compilationSucceeded()
  RunningTests --> CheckingOutput : testExecuted() [withinLimits]
  CheckingOutput --> RunningTests : checkPassed() [hasMoreTests]
}

state Suspended
Suspended : entry / saveEvaluationCheckpoint()

Evaluating --> Suspended : suspendEvaluation() [sandboxUnavailable]
Suspended --> Evaluating[H] : resumeEvaluation() [workerAvailable]

Compiling --> Rejected : applyVerdict(Rejected) [compilationError]
RunningTests --> Rejected : applyVerdict(Rejected) [limitOrRuntimeError]
CheckingOutput --> Accepted : applyVerdict(Accepted) [!hasMoreTests && outputValid]
CheckingOutput --> Rejected : applyVerdict(Rejected) [!outputValid]

state Accepted
Accepted : entry / updateScoreboard()

state Rejected
Rejected : entry / notifyParticipant()

state Rejudging
Rejudging : entry / clearPreviousTestResults()

state Disqualified
Disqualified : entry / excludeFromScoreboard()

Accepted --> Rejudging : markForRejudge() [testsChanged || appealApproved]
Rejected --> Rejudging : markForRejudge() [testsChanged || appealApproved]
Rejudging --> Evaluating : startEvaluation()

Accepted --> Disqualified : disqualify(reason) [violationConfirmed]
Rejected --> Disqualified : disqualify(reason) [violationConfirmed]
Disqualified --> Rejudging : markForRejudge() [moderatorAppealApproved]

Accepted --> [*] : archive() [contestFinished]
Rejected --> [*] : archive() [contestFinished]
Disqualified --> [*] : archive() [contestFinished]
@enduml
```

#### Пояснення ключових рішень
- **Складений стан `Evaluating` і псевдостан неглибокої історії `Evaluating[H]`:** перехід `suspendEvaluation() [sandboxUnavailable]` виходить із **межі** складеного стану `Evaluating`, тобто застосовний до будь-якого з трьох його підстанів (`Compiling`, `RunningTests`, `CheckingOutput`). Коли звільняється воркер (`resumeEvaluation() [workerAvailable]`), перехід у `Evaluating[H]` повертає об'єкт саме в той підстан, де сталася зупинка (наприклад, у `RunningTests` без повторної компіляції в `Compiling`). Натомість повторне тестування (`Rejudging --> Evaluating : startEvaluation()`) входить через межу складеного стану до його початкового псевдостану `[*]` → `Compiling`, оскільки після зміни тестів або чекера перевірка має початися з нуля.
- **Переходи до вердиктів безпосередньо з підстанів:** переходи `applyVerdict(Rejected)` і `applyVerdict(Accepted)` виходять із конкретних підстанів (`Compiling`, `RunningTests`, `CheckingOutput`), перетинаючи межу `Evaluating`. Це структурно забезпечує, що `Accepted` досяжний виключно після проходження `CheckingOutput` на останньому тесті.
- **Дії `entry` / `exit` та внутрішній перехід:** стан `RunningTests` має `entry / startTestTimer()` та `exit / stopTestTimer()`, тому оновлення метрик CPU/RAM змодельовано саме як **внутрішній перехід** `reportResourceUsage(timeMs, memMb) / recordPeakMetrics()`. На відміну від зовнішнього самопереходу, внутрішній перехід не викликає `exit`/`entry` і не скидає таймер виконання тесту.
- **Повнота вимог завдання:** на діаграмі **9 простих станів** (`Queued`, `Compiling`, `RunningTests`, `CheckingOutput`, `Suspended`, `Accepted`, `Rejected`, `Rejudging`, `Disqualified`) та **1 складений стан** (`Evaluating`), псевдостан історії `Evaluating[H]`, 16 переходів з охоронними умовами, 8 станів із діями `entry`/`exit`, 1 внутрішній перехід і кінцевий псевдостан `[*]`.

### 3.3. Таблиця станів і переходів

| № | З якого стану | Подія та охоронна умова | До якого стану | Коментар |
|---|---|---|---|---|
| 1 | `[*]` | *(створення після `UC08`)* | `Queued` | `entry / enqueueToJudgeQueue()` |
| 2 | `Queued` | `startEvaluation()` | `Evaluating` → `Compiling` | `exit / dequeueFromJudgeQueue()`, вхід через `[*]` складеного стану |
| 3 | `Compiling` | `compilationSucceeded()` | `RunningTests` | `exit / saveCompilerLog()`, `entry / startTestTimer()` |
| 4 | `Compiling` | `applyVerdict(Rejected) [compilationError]` | `Rejected` | Зберігається `compilerLog`, `entry / notifyParticipant()` |
| 5 | `RunningTests` | `reportResourceUsage(timeMs, memMb)` | `RunningTests` *(без зміни)* | Внутрішній перехід (`/ recordPeakMetrics()`); `entry`/`exit` не викликаються |
| 6 | `RunningTests` | `testExecuted() [withinLimits]` | `CheckingOutput` | `exit / stopTestTimer()`, передача виводу на чекер |
| 7 | `RunningTests` | `applyVerdict(Rejected) [limitOrRuntimeError]` | `Rejected` | Дострокова зупинка (fail-fast: TLE/MLE/RE) |
| 8 | `CheckingOutput` | `checkPassed() [hasMoreTests]` | `RunningTests` | Повернення до наступного `TestCase` |
| 9 | `CheckingOutput` | `applyVerdict(Accepted) [!hasMoreTests && outputValid]` | `Accepted` | Усі тести пройдено; `entry / updateScoreboard()` |
| 10 | `CheckingOutput` | `applyVerdict(Rejected) [!outputValid]` | `Rejected` | Помилка виводу (`WrongAnswer`) |
| 11 | `Evaluating` *(будь-який підстан)* | `suspendEvaluation() [sandboxUnavailable]` | `Suspended` | Перехід із межі складеного стану; `entry / saveEvaluationCheckpoint()` |
| 12 | `Suspended` | `resumeEvaluation() [workerAvailable]` | `Evaluating[H]` | Повернення через неглибоку історію в останній активний підстан |
| 13 | `Accepted` | `markForRejudge() [testsChanged \|\| appealApproved]` | `Rejudging` | `entry / clearPreviousTestResults()` |
| 14 | `Rejected` | `markForRejudge() [testsChanged \|\| appealApproved]` | `Rejudging` | Ініціюється `ProblemSetter` (`UC15`–`UC17`) |
| 15 | `Rejudging` | `startEvaluation()` | `Evaluating` → `Compiling` | Повний перезапуск через `[*]` (не через історію) |
| 16 | `Accepted` | `disqualify(reason) [violationConfirmed]` | `Disqualified` | Ініціюється `Moderator` (`UC19`); `entry / excludeFromScoreboard()` |
| 17 | `Rejected` | `disqualify(reason) [violationConfirmed]` | `Disqualified` | Дискваліфікація за порушення правил раунду |
| 18 | `Disqualified` | `markForRejudge() [moderatorAppealApproved]` | `Rejudging` | Узгоджено з `UC18` (альт. `5а`) та `UC16`–`UC17` ЛР 1 |
| 19 | `Accepted` | `archive() [contestFinished]` | `[*]` | Завершення активного життєвого циклу розв'язку |
| 20 | `Rejected` | `archive() [contestFinished]` | `[*]` | Завершення активного життєвого циклу розв'язку |
| 21 | `Disqualified` | `archive() [contestFinished]` | `[*]` | Завершення активного життєвого циклу розв'язку |

### 3.4. Перевірка проходження для двох послідовностей подій

#### Послідовність А (тимчасова пауза пісочниці під час прогону тестів, відновлення через історію `Evaluating[H]` та успішний вердикт `Accepted`)

Послідовність: `startEvaluation()` → `compilationSucceeded()` → `reportResourceUsage(14, 12)` → `suspendEvaluation() [sandboxUnavailable]` → `resumeEvaluation() [workerAvailable]` → `testExecuted() [withinLimits]` → `checkPassed() [hasMoreTests]` → `testExecuted() [withinLimits]` → `applyVerdict(Accepted) [!hasMoreTests && outputValid]` → `archive() [contestFinished]`.

| Крок | Подія та умова | Стан після події | Виконані дії (`entry`/`exit`/дія) |
|---|---|---|---|
| 0 | *(створення після `UC08`)* | `Queued` | `enqueueToJudgeQueue()` |
| 1 | `startEvaluation()` | `Evaluating / Compiling` | `dequeueFromJudgeQueue()`, `allocateSandboxContainer()` |
| 2 | `compilationSucceeded()` | `Evaluating / RunningTests` | `saveCompilerLog()`, `startTestTimer()` |
| 3 | `reportResourceUsage(14, 12)` | `Evaluating / RunningTests` | `recordPeakMetrics()` *(внутрішній перехід: `startTestTimer`/`stopTestTimer` не викликаються)* |
| 4 | `suspendEvaluation() [sandboxUnavailable]` | `Suspended` | `stopTestTimer()`, `saveEvaluationCheckpoint()` *(запам'ятовано підстан `RunningTests`)* |
| 5 | `resumeEvaluation() [workerAvailable]` | `Evaluating / RunningTests` | Повернення через `Evaluating[H]` одразу в `RunningTests` без повторної компіляції; `startTestTimer()` |
| 6 | `testExecuted() [withinLimits]` | `Evaluating / CheckingOutput` | `stopTestTimer()` |
| 7 | `checkPassed() [hasMoreTests]` | `Evaluating / RunningTests` | `startTestTimer()` *(перехід до наступного тесту)* |
| 8 | `testExecuted() [withinLimits]` | `Evaluating / CheckingOutput` | `stopTestTimer()` |
| 9 | `applyVerdict(Accepted) [!hasMoreTests && outputValid]` | `Accepted` | `updateScoreboard()` |
| 10 | `archive() [contestFinished]` | `[*]` | Активний життєвий цикл завершено |

#### Послідовність Б (провал `TimeLimitExceeded` як у `sub402` ЛР 3, перетестування після правки тестів `UC15`→`UC17`, дискваліфікація `UC19` та архівація)

Послідовність: `startEvaluation()` → `compilationSucceeded()` → `testExecuted() [withinLimits]` → `checkPassed() [hasMoreTests]` → `applyVerdict(Rejected) [limitOrRuntimeError]` → `markForRejudge() [testsChanged]` → `startEvaluation()` → `compilationSucceeded()` → `testExecuted() [withinLimits]` → `applyVerdict(Accepted) [!hasMoreTests && outputValid]` → `disqualify(reason) [violationConfirmed]` → `archive() [contestFinished]`.

| Крок | Подія та умова | Стан після події | Виконані дії (`entry`/`exit`/дія) |
|---|---|---|---|
| 0 | *(створення після `UC08`)* | `Queued` | `enqueueToJudgeQueue()` |
| 1 | `startEvaluation()` | `Evaluating / Compiling` | `dequeueFromJudgeQueue()`, `allocateSandboxContainer()` |
| 2 | `compilationSucceeded()` | `Evaluating / RunningTests` | `saveCompilerLog()`, `startTestTimer()` |
| 3 | `testExecuted() [withinLimits]` | `Evaluating / CheckingOutput` | `stopTestTimer()` *(тест №1 пройшов ліміти)* |
| 4 | `checkPassed() [hasMoreTests]` | `Evaluating / RunningTests` | `startTestTimer()` *(перехід до тесту №2)* |
| 5 | `applyVerdict(Rejected) [limitOrRuntimeError]` | `Rejected` | `stopTestTimer()`, `notifyParticipant()` *(провал за TLE на тесті №2)* |
| 6 | `markForRejudge() [testsChanged]` | `Rejudging` | `clearPreviousTestResults()` *(жюрі оновило ліміт/тести)* |
| 7 | `startEvaluation()` | `Evaluating / Compiling` | Повний перезапуск через `[*]` (не через історію); `allocateSandboxContainer()` |
| 8 | `compilationSucceeded()` | `Evaluating / RunningTests` | `saveCompilerLog()`, `startTestTimer()` |
| 9 | `testExecuted() [withinLimits]` | `Evaluating / CheckingOutput` | `stopTestTimer()` |
| 10 | `applyVerdict(Accepted) [!hasMoreTests && outputValid]` | `Accepted` | `updateScoreboard()` |
| 11 | `disqualify(reason) [violationConfirmed]` | `Disqualified` | `excludeFromScoreboard()` *(підтверджено плагіат у `UC18`–`UC19`)* |
| 12 | `archive() [contestFinished]` | `[*]` | Активний життєвий цикл завершено |

**Перевірка детермінованості:** у кожному стані всі вихідні переходи мають або різні імена подій, або взаємовиключні охоронні умови (наприклад, у `CheckingOutput` умови `[!hasMoreTests && outputValid]` і `[!outputValid]` не перетинаються, а `checkPassed()` має окрему умову `[hasMoreTests]`). Жодна подія не призводить до неоднозначного розгалуження.

### 3.5. Пояснення навмисно відсутніх переходів (закодовані бізнес-правила)

Структура діаграми станів свідомо забороняє низку небезпечних переходів самою відсутністю стрілок:

| Навмисно відсутній перехід | Бізнес-правило предметної області, яке він кодує |
|---|---|
| `Queued` → `Accepted` та `Compiling` → `Accepted` | **Заборона обходу перевірки:** розв'язок не може отримати статус `Accepted` напряму з черги чи одразу після компіляції — він зобов'язаний пройти `RunningTests` і підтвердження чекера в `CheckingOutput`. |
| `Evaluating` *(та будь-який його підстан)* → `Rejudging` | **Заборона конкурентного перетестування (race condition):** поки розв'язок уже виконується в пісочниці, подія `markForRejudge()` не перериває й не дублює перевірку; перетестування допустиме лише після отримання фінального стану (`Accepted`, `Rejected`, `Disqualified`). |
| `Disqualified` → `Accepted` *(напряму)* | **Заборона ручного «відбілювання» вердикту:** навіть якщо модератор задовольнив апеляцію учасника (`moderatorAppealApproved`), дискваліфікований сабміт не може напряму повернутися в `Accepted` — він зобов'язаний пройти шлях `Disqualified` → `Rejudging` → `Evaluating`, щоб заново підтвердити `TestRunResult` і перерахувати `ScoreboardEntry`. |
| `Queued` / `Evaluating` / `Suspended` / `Rejudging` → `[*]` | **Заборона архівації незавершеної перевірки:** контест не може перевести в архів сабміти, для яких ще не обчислено фінальний вердикт. |

### 3.6. Перевірка узгодженості подій діаграми станів із методами класу `Submission` (ЛР 2)

| Подія / дія на діаграмі станів (`lab05_state.puml`) | Відповідний метод `Submission` у ЛР 2 (`lab02_classes.puml`) | Статус узгодженості |
|---|---|---|
| Створення об'єкта (`[*]` → `Queued`) | `validateConstraints(maxSizeKb, allowedLanguages): boolean` | **Наявний у ЛР 2** (передумова створення `Submission` у `UC08`) |
| `startEvaluation()` | `startEvaluation(): void` | **Наявний у ЛР 2** (точний збіг сигнатури) |
| `applyVerdict(Accepted)` / `applyVerdict(Rejected)` | `applyVerdict(status: SubmissionStatus, timeMs: int, memoryMb: int): void` | **Наявний у ЛР 2** (точний збіг імені; параметри `timeMs`, `memoryMb` скорочено на підписах стрілок для читабельності) |
| `markForRejudge()` | `markForRejudge(): void` | **Наявний у ЛР 2** (точний збіг сигнатури) |
| `disqualify(reason)` | `disqualify(reason: String): void` | **Наявний у ЛР 2** (точний збіг сигнатури) |
| `getEntityId()`, `getAuditSummary()` *(не змінюють стан)* | `getEntityId(): String`, `getAuditSummary(): String` | **Наявні у ЛР 2** (читання для `Auditable`, не є подіями переходу) |
| `compilationSucceeded()`, `testExecuted()`, `checkPassed()` | *Виявлені в ЛР 5 як підподії виконання `startEvaluation()`* | **Уточнення ЛР 5** — деталізують зворотні виклики від `SandboxRunner` усередині `Evaluating`; зафіксовані в `glossary.md` для ЛР 6 і ЛР 11 |
| `reportResourceUsage(timeMs, memMb)` | *Виявлений у ЛР 5 внутрішній перехід* | **Уточнення ЛР 5** — оновлює `executionTimeMs` і `memoryUsedMb` під час `RunningTests` |
| `suspendEvaluation()`, `resumeEvaluation()` | *Виявлені в ЛР 5 для стану `Suspended` і `Evaluating[H]`* | **Уточнення ЛР 5** — забезпечують відмовостійкість воркера пісочниці; зафіксовані в `glossary.md` для ЛР 11 |
| `archive()` | *Виявлена в ЛР 5 подія фіналізації* | **Уточнення ЛР 5** — переводить сабміт у термінальний стан `[*]` після `ContestStatus.Finished` |

## 4. Узгодженість з попередніми лабами

| Елемент | Де вже є | Що змінилося |
|---|---|---|
| Клас `Submission` та його 5 основних методів | `lab02/lab02_classes.puml`, `glossary.md` | Усі 5 методів зміни стану (`validateConstraints`, `startEvaluation`, `applyVerdict`, `markForRejudge`, `disqualify`) задіяно в діаграмі; 7 додаткових деталізуючих подій зафіксовано в `glossary.md` як уточнення для ЛР 6 і ЛР 11 без зміни зданої папки `lab02/` |
| Статуси `SubmissionStatus` та складений стан `Evaluating` | `glossary.md` (розд. 3), `lab04/lab04_activity.puml` | Збережено всі 8 значень (`Queued`, `Compiling`, `RunningTests`, `CheckingOutput`, `Accepted`, `Rejected`, `Rejudging`, `Disqualified`) і групування `Evaluating`; додано операційний стан `Suspended` у `glossary.md` для осмисленої роботи псевдостану історії `Evaluating[H]` |
| Сценарій `UC07` (`UC08`, `UC09`) та апеляції `UC16`–`UC19` | `lab01/lab01_report.md`, `lab04/lab04_activity.puml` | Підстани `Compiling` → `RunningTests` → `CheckingOutput` і цикл `hasMoreTests` збігаються з потоком ЛР 4; перехід `Disqualified` → `Rejudging [moderatorAppealApproved]` узгоджено з альтернативою `5а` специфікації `UC18` (ЛР 1) |
| Архітектура `JudgeQueue` та `SandboxCluster` | `lab03/lab03_components.puml`, `lab03/lab03_deployment.puml` | Дії `enqueueToJudgeQueue()`, `allocateSandboxContainer()`, `saveEvaluationCheckpoint()` та приклад `sub402` (TLE на тесті №2) напряму відображають компоненти й об'єкти ЛР 3 |

## 5. Використання ШІ

**Що запитувалося в ШІ:** після самостійного визначення станів, заборонених переходів і ролі історії (кроки 1–6 методики) оформити PlantUML-код діаграми станів `Submission` та перевірити детермінованість переходів і коректність синтаксису `Evaluating[H]` для актуального PlantUML.

**Що запропонував ШІ (чернетка):** пласку діаграму станів, де перехід `suspendEvaluation()` виходив лише з `Compiling`, внутрішній перехід `reportResourceUsage()` був намальований як зовнішній самоперехід `RunningTests --> RunningTests`, а `Disqualified` мав прямий перехід у `Accepted` при задоволенні апеляції.

**Що прийнято, змінено або відкинуто:**

| Рішення в чернетці ШІ | Дія | Обґрунтування |
|---|---|---|
| Перехід `suspendEvaluation()` лише з `Compiling` | Перенесено на межу складеного стану `Evaluating` | Якщо пауза можлива лише з одного підстану, псевдостан історії `Evaluating[H]` втрачає сенс; вихід із межі робить історію осмисленою для всіх трьох підстанів |
| Зовнішній самоперехід `RunningTests --> RunningTests` для телеметрії | Замінено на внутрішній перехід усередині `RunningTests` | Зовнішній самоперехід викликав би `exit / stopTestTimer()` та `entry / startTestTimer()`, що збивало б вимір часу виконання тесту |
| Прямий перехід `Disqualified --> Accepted` при апеляції | Замінено на `Disqualified --> Rejudging [moderatorAppealApproved]` | Унеможливлює обхід повторної перевірки та забезпечує коректний перерахунок `ScoreboardEntry` |
| Розбиття подій у `CheckingOutput` без взаємовиключних умов | Додано взаємовиключні охоронні умови `[hasMoreTests]`, `[!hasMoreTests && outputValid]`, `[!outputValid]` | Забезпечує строгу детермінованість автомата в кожній точці |

## 6. Висновки

Для доменного класу `Submission` платформи `CodeArena` побудовано діаграму станів, що охоплює 9 простих станів, 1 складений стан `Evaluating` (`Compiling` → `RunningTests` → `CheckingOutput`), псевдостан неглибокої історії `Evaluating[H]`, дії входу/виходу (`entry`/`exit`) у 8 станах, внутрішній перехід `reportResourceUsage(...)`, 16 переходів з охоронними умовами та кінцевий псевдостан `[*]`.

Перевірка на двох послідовностях подій підтвердила детермінованість реакцій автомата й коректну роботу історії при тимчасовому призупиненні пісочниці (`Suspended` → `Evaluating[H]`) на відміну від повного перезапуску при `Rejudging`. Самою структурою діаграми закодовано чотири критичні бізнес-правила (зокрема неможливість прямого переходу в `Accepted` в обхід `CheckingOutput` або з `Disqualified`, а також заборону перетестування під час активного виконання). Перевірка узгодженості з ЛР 2 підтвердила задіяння всіх 5 методів зміни стану `Submission` та виявила 7 уточнюючих подій, які зафіксовано в `glossary.md` для діаграми послідовності (ЛР 6) і кодогенерації (ЛР 11).
