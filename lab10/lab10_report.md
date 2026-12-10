# Лабораторна робота №10. BPMN-модель бізнес-процесу та генерація тест-кейсів на основі моделей

**Студент:** Грицай Іван Вікторович, ІПЗ-23-5 · **Предметна область:** Платформа для змагань з програмування (`CodeArena`, див. [lab01](../lab01/lab01_report.md))

## 1. Мета

Побудувати стандартизовану модель бізнес-процесу платформи `CodeArena` у нотації **BPMN 2.0** (`UC07`–`UC09` із пулами, доріжками, подіями повідомлень, межовим таймером SLA, паралельними та ексклюзивними шлюзами й обмеженим циклом відновлення), узгодити її з діаграмою діяльності (ЛР 4) і результатами верифікації (ЛР 8), а також систематично згенерувати набір тест-кейсів за підходом **MBT (Model-Based Testing)** на основі діаграми станів `Submission` (ЛР 5) та BPMN-моделі для автоматизації тестування в Лабораторній роботі №11.

## 2. Опис обраного бізнес-процесу, учасників і тригерів

Для BPMN-моделювання обрано центральний наскрізний процес `CodeArena` — **«Приймання та перевірка розв'язку (`UC07`, `UC08`, `UC09`)»**, що починається з отримання вихідного коду від учасника й завершується доставкою фінального вердикту або ескалацією інфраструктурного збою.

**Учасники процесу (пули та доріжки):**
- **Пул «Учасник (`Participant`)»** *(згорнутий пул)* — зовнішній користувач, внутрішній процес якого за межами нашої системи; взаємодіє з `CodeArena` лише повідомленнями (надсилає код і задачу; отримує помилку валідації або фінальний вердикт).
- **Пул «Пісочниця (`SandboxRunner`)»** *(розгорнутий пул)* — незалежна зовнішня ізольована система (`<<system>>` у ЛР 1, `SandboxCluster` у ЛР 3 і ЛР 9), яка запускається за повідомленням «Запит на компіляцію», компілює код у контейнері, готує бінарний артефакт із логом і повертає повідомлення «Результат компіляції».
- **Пул «Платформа `CodeArena`»** *(розгорнутий пул із двома доріжками за контейнерами C4 з ЛР 9)*:
  - доріжка **`Core API`** — валідація запиту, створення `Submission [Queued]`, завантаження `TestCase` і чекера, збереження `TestRunResult`, оновлення `ScoreboardEntry` (публічне або закрите жюрі) та надсилання фінального вердикту;
  - доріжка **`JudgeWorker`** — оркестрація компіляції, виконання тестів, контроль доступності пісочниці з обмеженим циклом пауз (`BoundedSuspensions` із ЛР 8), контроль 15-секундного SLA-таймера (С2 із ЛР 9) та фіксація підсумкового вердикту.

**Тригери та завершення:**
- *Початкова подія:* повідомлення «Отримано розв'язок» від `Participant`.
- *Кінцеві події `CodeArena` (4):* «Відхилено при валідації», «Ескальовано адміністратору» (після вичерпання `MAX_SUSPENDS = 3`), «SLA-сповіщення надіслано» (неперервна гілка таймера `15 с`) та кінцева подія повідомлення «Перевірку завершено» (повертає вердикт учаснику).

## 3. Частина А: BPMN-модель процесу

Файли моделі: [lab10_process.bpmn](lab10_process.bpmn) (BPMN 2.0 XML із повною секцією `bpmndi:BPMNDiagram`) та векторне зображення [lab10_bpmn.svg](lab10_bpmn.svg).

![BPMN-модель процесу «Приймання та перевірка розв'язку» (CodeArena)](lab10_bpmn.svg)

### 3.1. Пояснення логіки пулів, подій і шлюзів
- **Правило потоків BPMN 2.0:** усі 36 потоків послідовності (33 у `CodeArena` + 3 у `SandboxRunner`) проходять строго в межах своїх пулів; між пулами проходять виключно 5 потоків повідомлень (`m1`–`m5`).
- **Паралельність (AND-шлюзи `ca_PG1` / `ca_PG2`):** після створення `Submission [Queued]` паралельний шлюз одночасно запускає завантаження `TestCase` і чекера в доріжці `Core API` та відправку коду в пул `SandboxRunner` (`m3`) з очікуванням проміжної події повідомлення «Результат компіляції» (`m4`). Парний AND-шлюз `ca_PG2` синхронізує обидві гілки без жодних дострокових виходів усередині паралельного блоку.
- **Цикл відмовостійкості з гарантованим виходом (`ca_XOR3` → `ca_XOR4`):** якщо пісочниця тимчасово недоступна (`Пісочниця доступна? = ні`), шлюз «Ліміт пауз вичерпано?» перевіряє лічильник `suspendCount < MAX_SUSPENDS` (`3`): поки ліміт не вичерпано (`ні`), процес повертається до повторного виконання тесту; після третьої паузи (`так`) керування передається користувацькому завданню `UserTask` «Ескалювати збій адміністратору» та завершується подією «Ескальовано адміністратору». Це прямо усуває контрприклад живучості В5 (Р3) із ЛР 8.
- **Неперервна межова подія-таймер (`ca_TM`, `15 с`):** закріплена на завданні «Виконати `TestCase` і чекер у пісочниці» з `cancelActivity="false"`. Якщо перевірка триває понад 15 с (поріг сценарію С2 з ЛР 9), паралельно спрацьовує сервісне завдання «Зафіксувати попередження SLA», не перериваючи саму перевірку розв'язку.
- **Цикл прогону тестів (`ca_XOR5`) і заморозка (`ca_XOR6`):** після збереження `TestRunResult` шлюз «Є ще тести і пройдено?» повертає потік до наступного тесту (скінченна кількість `TestCase`, fail-fast при першому провалі) або переходить до фіксації фінального вердикту. Потім `ca_XOR_M1` зливає гілки помилки компіляції та завершення тестів, а `ca_XOR6` / `ca_XOR_M2` розділяють і зливають публічне й закрите оновлення `ScoreboardEntry`.

**Склад BPMN-моделі:** 3 пули (1 згорнутий, 2 розгорнуті), 2 доріжки в `CodeArena`, **15 завдань 4 типів** (10 `serviceTask`, 2 `sendTask`, 1 `userTask`, 2 `task`), 2 початкові події повідомлення, 5 кінцевих подій (2 з них — події повідомлення), 1 проміжна подія повідомлення, 1 неперервний межовий таймер (`PT15S`), 2 паралельні та 8 ексклюзивних шлюзів, 36 потоків послідовності й **5 потоків повідомлень**.

### 3.2. Таблиця узгодженості BPMN-моделі з діаграмою діяльності (ЛР 4) та усунення розбіжностей ЛР 8

| № | Діаграма діяльності (ЛР 4) | BPMN-модель (ЛР 10) | Характер зміни / усунена розбіжність |
|---|---|---|---|
| 1 | Доріжка `Participant` із діями подачі й перегляду | Згорнутий пул «Учасник (`Participant`)» із потоками повідомлень `m1`, `m2`, `m5` | Узгоджено з правилами BPMN: зовнішній клієнт моделюється згорнутим пулом |
| 2 | Доріжка `SandboxRunner` усередині однієї діаграми | Окремий розгорнутий пул «Пісочниця (`SandboxRunner`)» із потоками повідомлень `m3`, `m4` | Уточнено межу незалежної зовнішньої системи (`SandboxCluster`, ЛР 3/9) |
| 3 | Єдина доріжка `CodeArena` | Пул «Платформа `CodeArena`» із двома доріжками `Core API` та `JudgeWorker` | Деталізовано відповідно до C4-контейнерів ADR-001 (ЛР 9) |
| 4 | `fork` / `end fork` (завантаження `TestCase` паралельно з компіляцією) | Паралельні шлюзи `ca_PG1` / `ca_PG2` і проміжна подія «Результат компіляції» | Збережено без порушення парності шлюзів |
| 5 | Відсутня обробка тимчасової недоступності пісочниці (`Suspended`) | Додано шлюзи `ca_XOR3` («Пісочниця доступна?»), `ca_XOR4` («Ліміт пауз вичерпано?») та `UserTask` ескалації | **Усунено розбіжність Р3 (живучість В5 із ЛР 8) та Р6 (спрощення ЛР 4):** цикл має гарантований вихід при `suspendCount = 3` |
| 6 | Відсутній контроль часу обробки сабміту | Додано неперервний межовий таймер `15 с` (`PT15S`) із завданням SLA-моніторингу | Реалізовано вимірювану міру сценарію продуктивності С2 із ЛР 9 (`≤ 15 с`) |
| 7 | Рішення `if` валідації, компіляції, циклу тестів та заморозки таблиці | Ексклюзивні шлюзи `ca_XOR1`, `ca_XOR2`, `ca_XOR5`, `ca_XOR6` і шлюзи злиття `ca_XOR_M1`, `ca_XOR_M2` | Повна відповідність функціональній логіці `UC07`–`UC09` |

## 4. Частина Б: генерація тест-кейсів на основі моделей (MBT)

### 4.1. Діаграма станів `Submission` із пронумерованими переходами

Файл: [lab10_state_numbered.puml](lab10_state_numbered.puml). Розгорнутий складений стан `Evaluating` дає 24 плоскі переходи (`T1`–`T9`, `T10a/b/c`, `T11a/b/c`, `T12`–`T20`) та 1 внутрішній перехід `I1`, що дослівно відповідає підрахунку `E = 24`, `N = 11`, `V(G) = 15` із ЛР 9.

```plantuml
@startuml
title Діаграма станів Submission (Лаб. 5) з нумерацією переходів T1–T20 та I1
hide empty description

[*] --> Queued : T1

state Queued
Queued : entry / enqueueToJudgeQueue()
Queued : exit / dequeueFromJudgeQueue()

Queued --> Evaluating : T2 startEvaluation()

state Evaluating {
  [*] --> Compiling

  state Compiling
  Compiling : entry / allocateSandboxContainer()
  Compiling : exit / saveCompilerLog()

  state RunningTests
  RunningTests : entry / startTestTimer()
  RunningTests : exit / stopTestTimer()
  RunningTests : I1 reportResourceUsage(timeMs, memMb) / recordPeakMetrics()

  state CheckingOutput

  Compiling --> RunningTests : T3 compilationSucceeded()
  RunningTests --> CheckingOutput : T5 testExecuted() [withinLimits]
  CheckingOutput --> RunningTests : T7 checkPassed() [hasMoreTests]
}

state Suspended
Suspended : entry / saveEvaluationCheckpoint()

Evaluating --> Suspended : T10a/b/c suspendEvaluation() [sandboxUnavailable]
Suspended --> Evaluating[H] : T11a/b/c resumeEvaluation() [workerAvailable]

Compiling --> Rejected : T4 applyVerdict(Rejected) [compilationError]
RunningTests --> Rejected : T6 applyVerdict(Rejected) [limitOrRuntimeError]
CheckingOutput --> Accepted : T8 applyVerdict(Accepted) [!hasMoreTests && outputValid]
CheckingOutput --> Rejected : T9 applyVerdict(Rejected) [!outputValid]

state Accepted
Accepted : entry / updateScoreboard()

state Rejected
Rejected : entry / notifyParticipant()

state Rejudging
Rejudging : entry / clearPreviousTestResults()

state Disqualified
Disqualified : entry / excludeFromScoreboard()

Accepted --> Rejudging : T12 markForRejudge() [testsChanged || appealApproved]
Rejected --> Rejudging : T13 markForRejudge() [testsChanged || appealApproved]
Rejudging --> Evaluating : T14 startEvaluation()

Accepted --> Disqualified : T15 disqualify(reason) [violationConfirmed]
Rejected --> Disqualified : T16 disqualify(reason) [violationConfirmed]
Disqualified --> Rejudging : T17 markForRejudge() [moderatorAppealApproved]

Accepted --> [*] : T18 archive() [contestFinished]
Rejected --> [*] : T19 archive() [contestFinished]
Disqualified --> [*] : T20 archive() [contestFinished]
@enduml
```

### 4.2. Таблиця «стан × подія» (`Submission`)

Прочерк (`—`) позначає **прихований шлях (sneak path)**: у цьому стані подія має бути відхилена без зміни стану і без виклику `entry`/`exit`.

| Подія \ Стан | `Queued` | `Compiling` | `RunningTests` | `CheckingOutput` | `Suspended` | `Accepted` | `Rejected` | `Rejudging` | `Disqualified` |
|---|---|---|---|---|---|---|---|---|---|
| `startEvaluation()` | **T2** → `Compiling` | — | — | — | — | — | — | **T14** → `Compiling` | — |
| `compilationSucceeded()` | — | **T3** → `RunningTests` | — | — | — | — | — | — | — |
| `testExecuted()` | — | — | **T5** `[withinLimits]` → `CheckingOutput` | — | — | — | — | — | — |
| `checkPassed()` | — | — | — | **T7** `[hasMoreTests]` → `RunningTests` | — | — | — | — | — |
| `applyVerdict(Accepted)` | — *(ТК-19)* | — | — | **T8** `[!hasMoreTests && outputValid]` → `Accepted` | — | — | — | — | — *(ТК-21)* |
| `applyVerdict(Rejected)` | — | **T4** `[compilationError]` → `Rejected` | **T6** `[limitOrRuntimeError]` → `Rejected` | **T9** `[!outputValid]` → `Rejected` | — | — | — | — | — |
| `suspendEvaluation()` | — | **T10a** `[sandboxUnavailable]` → `Suspended` | **T10b** `[sandboxUnavailable]` → `Suspended` | **T10c** `[sandboxUnavailable]` → `Suspended` | — | — | — | — | — |
| `resumeEvaluation()` | — | — | — | — | **T11a/b/c** `[workerAvailable]` → `H` (`savedSubstate`) | — | — | — | — |
| `markForRejudge()` | — | — | — *(ТК-20)* | — | — | **T12** `[testsChanged \|\| appealApproved]` → `Rejudging` | **T13** `[testsChanged \|\| appealApproved]` → `Rejudging` | — | **T17** `[moderatorAppealApproved]` → `Rejudging` |
| `disqualify(reason)` | — | — *(ТК-23)* | — | — | — | **T15** `[violationConfirmed]` → `Disqualified` | **T16** `[violationConfirmed]` → `Disqualified` | — | — |
| `archive()` | — | — | — | — | — *(ТК-22)* | **T18** `[contestFinished]` → `[*]` | **T19** `[contestFinished]` → `[*]` | — | **T20** `[contestFinished]` → `[*]` |
| `reportResourceUsage()` | — | — | **I1** *(внутрішній, ТК-24)* | — | — | — | — | — | — |

*(Примітка: перехід `T1` — початковий `[*] --> Queued`, тому не має події. Із `9 × 12 = 108` клітинок таблиці дозволені переходи займають 22 клітинки, враховуючи об'єднану клітинку `T11a/b/c` та `I1`, а решта 86 клітинок — приховані шляхи; 5 найкритичніших із них перевірено тестами ТК-19–ТК-23, а решту в ЛР 11 можна покрити параметризованим юніт-тестом.)*

### 4.3. Уточнення охоронної умови для граничного тестування

На діаграмі станів ЛР 5 охоронна умова `[withinLimits]` на переході `T5` (`testExecuted()`) була записана якісно. Для побудови граничних тестів уточнюємо її до точної перевірюваної формули (узгоджено з `TestRunResult.isWithinLimits(timeLimitMs, memoryLimitMb)` із ЛР 2 та прикладом `problemA` з ЛР 3):

```text
withinLimits  ⇔  (timeMs ≤ problem.timeLimitMs) ∧ (memoryMb ≤ problem.memoryLimitMb)
```

Обидві нерівності — **нестрогі** (`≤`), тобто точний збіг із лімітом (`1000 мс` при `timeLimitMs = 1000`) вважається проходженням обмеження, а перевищення на `1 мс` (`1001 мс`) — порушенням ліміту (`TimeLimitExceeded`). Для граничних тестів ТК-16–ТК-18 фіксуємо `problemA.timeLimitMs = 1000`, `memoryLimitMb = 256`, `memoryMb = 48` і перевіряємо значення `timeMs ∈ {999, 1000, 1001}`.

### 4.4. Таблиця тест-кейсів (`Submission`, 24 тест-кейси)

Усі тест-кейси збережено в стандартному форматі CSV (`;`, UTF-8): [lab10_test_cases.csv](lab10_test_cases.csv).

Для розгорнутої діаграми станів `Submission` у ЛР 9 отримано `V(G) = 15`. Сформовано **15 тестових послідовностей (ТК-01–ТК-15)**, що дорівнює `V(G) = 15` і покриває всі 24 переходи `T1`–`T20` (включно з `T10a/b/c` і `T11a/b/c`). Математична перевірка рангу матриці інцидентності показала, що серед допустимих за семантикою неглибокої історії `Evaluating[H]` шляхів максимальний лінійно незалежний базис має розмірність **13** (ТК-01–ТК-13), оскільки історія жорстко спарює `T10a↔T11a`, `T10b↔T11b`, `T10c↔T11c` і виключає 2 неможливі перехресні цикли через `Suspended`; тести ТК-14 і ТК-15 доповнюють набір до 15 послідовностей і покривають критичні пари переходів (`T11a → T4` та `T7 → T6`, що відповідає `sub402` із ЛР 3).

| ID | Назва | Вид | Передумова | Кроки (події) | Очікуваний результат | Що покриває |
|---|---|---|---|---|---|---|
| ТК-01 | Успішна перевірка (1 тест) і архівація | Покриття переходів / Базовий шлях | Створено валідний Submission після UC08 (стан Queued) | startEvaluation(); compilationSucceeded(); testExecuted() [timeMs=14<=1000, memMb=12<=256]; applyVerdict(Accepted) [!hasMoreTests && outputValid]; archive() [contestFinished] | Послідовність: Queued -> Compiling -> RunningTests -> CheckingOutput -> Accepted -> [*]; викликано enqueue/dequeue, allocate/saveCompilerLog, start/stopTestTimer, updateScoreboard() | T1, T2, T3, T5, T8, T18 |
| ТК-02 | Помилка компіляції та архівація | Покриття переходів / Базовий шлях | Створено валідний Submission (стан Queued) | startEvaluation(); applyVerdict(Rejected) [compilationError]; archive() [contestFinished] | Послідовність: Queued -> Compiling -> Rejected -> [*]; збережено compilerLog; викликано notifyParticipant() | T1, T2, T4, T19 |
| ТК-03 | Перевищення ліміту або помилка виконання на тесті | Покриття переходів / Базовий шлях | Створено валідний Submission (стан Queued) | startEvaluation(); compilationSucceeded(); applyVerdict(Rejected) [limitOrRuntimeError: TLE]; archive() [contestFinished] | Послідовність: Queued -> Compiling -> RunningTests -> Rejected -> [*]; stopTestTimer() і notifyParticipant() виконано | T1, T2, T3, T6, T19 |
| ТК-04 | Неправильна відповідь (WrongAnswer) чекера | Покриття переходів / Базовий шлях | Створено валідний Submission (стан Queued) | startEvaluation(); compilationSucceeded(); testExecuted() [withinLimits]; applyVerdict(Rejected) [!outputValid]; archive() [contestFinished] | Послідовність: Queued -> Compiling -> RunningTests -> CheckingOutput -> Rejected -> [*]; викликано notifyParticipant() | T1, T2, T3, T5, T9, T19 |
| ТК-05 | Багатотестовий цикл (2 тести) з успішним Accepted | Покриття переходів / Базовий шлях | Створено валідний Submission для задачі з 2 тестами (Queued) | startEvaluation(); compilationSucceeded(); testExecuted() [withinLimits]; checkPassed() [hasMoreTests]; testExecuted() [withinLimits]; applyVerdict(Accepted) [!hasMoreTests && outputValid]; archive() [contestFinished] | Цикл RunningTests -> CheckingOutput -> RunningTests виконано 2 рази; фінальний стан Accepted -> [*]; updateScoreboard() викликано | T1, T2, T3, T5, T7, T8, T18 |
| ТК-06 | Призупинення і відновлення [H] на етапі Compiling | Покриття переходів / Базовий шлях | Створено валідний Submission (Queued) | startEvaluation(); suspendEvaluation() [sandboxUnavailable]; resumeEvaluation() [workerAvailable]; compilationSucceeded(); testExecuted() [withinLimits]; applyVerdict(Accepted); archive() | У Suspended збережено savedSubstate=Compiling; resumeEvaluation повертає через Evaluating[H] саме в Compiling; далі Accepted -> [*] | T1, T2, T10a, T11a, T3, T5, T8, T18 |
| ТК-07 | Призупинення і відновлення [H] на етапі RunningTests | Покриття переходів / Базовий шлях | Створено валідний Submission (Queued) | startEvaluation(); compilationSucceeded(); suspendEvaluation() [sandboxUnavailable]; resumeEvaluation() [workerAvailable]; testExecuted() [withinLimits]; applyVerdict(Accepted); archive() | У Suspended збережено savedSubstate=RunningTests; resumeEvaluation повертає одразу в RunningTests без повторної компіляції; далі Accepted -> [*] | T1, T2, T3, T10b, T11b, T5, T8, T18 |
| ТК-08 | Призупинення і відновлення [H] на етапі CheckingOutput | Покриття переходів / Базовий шлях | Створено валідний Submission (Queued) | startEvaluation(); compilationSucceeded(); testExecuted() [withinLimits]; suspendEvaluation() [sandboxUnavailable]; resumeEvaluation() [workerAvailable]; applyVerdict(Accepted); archive() | У Suspended збережено savedSubstate=CheckingOutput; resumeEvaluation повертає в CheckingOutput; фінал Accepted -> [*] | T1, T2, T3, T5, T10c, T11c, T8, T18 |
| ТК-09 | Перетестування (Rejudge) після Accepted | Покриття переходів / Базовий шлях | Створено валідний Submission (Queued) | startEvaluation(); compilationSucceeded(); testExecuted(); applyVerdict(Accepted); markForRejudge() [testsChanged]; startEvaluation(); compilationSucceeded(); testExecuted(); applyVerdict(Accepted); archive() | Після markForRejudge викликано clearPreviousTestResults(); повторний startEvaluation входить у Compiling (не через історію); фінал Accepted -> [*] | T1, T2, T3, T5, T8, T12, T14, T18 |
| ТК-10 | Перетестування (Rejudge) після Rejected | Покриття переходів / Базовий шлях | Створено валідний Submission (Queued) | startEvaluation(); applyVerdict(Rejected) [compilationError]; markForRejudge() [appealApproved]; startEvaluation(); compilationSucceeded(); testExecuted(); applyVerdict(Accepted); archive() | Після задоволеної технічної апеляції розв'язок проходить Rejudging -> Compiling -> Accepted -> [*] | T1, T2, T4, T13, T14, T3, T5, T8, T18 |
| ТК-11 | Дискваліфікація Accepted-розв'язку за плагіат | Покриття переходів / Базовий шлях | Створено валідний Submission (Queued) | startEvaluation(); compilationSucceeded(); testExecuted(); applyVerdict(Accepted); disqualify(reason) [violationConfirmed]; archive() [contestFinished] | Перехід Accepted -> Disqualified викликає excludeFromScoreboard(); фінал [*] | T1, T2, T3, T5, T8, T15, T20 |
| ТК-12 | Дискваліфікація Rejected-розв'язку за порушення правил | Покриття переходів / Базовий шлях | Створено валідний Submission (Queued) | startEvaluation(); applyVerdict(Rejected) [compilationError]; disqualify(reason) [violationConfirmed]; archive() [contestFinished] | Перехід Rejected -> Disqualified викликає excludeFromScoreboard(); фінал [*] | T1, T2, T4, T16, T20 |
| ТК-13 | Апеляція на дискваліфікацію через Rejudging | Покриття переходів / Базовий шлях | Створено валідний Submission (Queued) | startEvaluation(); compilationSucceeded(); testExecuted(); applyVerdict(Accepted); disqualify(reason) [violationConfirmed]; markForRejudge() [moderatorAppealApproved]; startEvaluation(); compilationSucceeded(); testExecuted(); applyVerdict(Accepted); archive() | Disqualified переходить у Rejudging (заборонено напряму в Accepted), заново проходить Evaluating і повертається в Accepted -> [*] | T1, T2, T3, T5, T8, T15, T17, T14, T18 |
| ТК-14 | Пауза в Compiling із подальшою помилкою компіляції | Базовий шлях / Пара переходів | Створено валідний Submission (Queued) | startEvaluation(); suspendEvaluation() [sandboxUnavailable]; resumeEvaluation() [workerAvailable]; applyVerdict(Rejected) [compilationError]; archive() | Покриває пару T11a -> T4: після відновлення Compiling завершується помилкою компіляції та Rejected -> [*] | T1, T2, T10a, T11a, T4, T19 |
| ТК-15 | Провал на тесті №2 за часом (сценарій sub402 ЛР 3) | Базовий шлях / Пара переходів | Створено валідний Submission для problemA (timeLimitMs=1000, 2 тести) | startEvaluation(); compilationSucceeded(); testExecuted() [14 мс]; checkPassed() [hasMoreTests]; applyVerdict(Rejected) [limitOrRuntimeError: 1002 мс]; archive() | Покриває пару T7 -> T6 (fail-fast): тест №1 пройдено, на тесті №2 TLE -> Rejected -> [*] | T1, T2, T3, T5, T7, T6, T19 |
| ТК-16 | Граничне значення [withinLimits]: timeMs дорівнює ліміту (1000 мс) | Граничне значення | Submission у стані RunningTests; problemA.timeLimitMs=1000, memoryLimitMb=256 | testExecuted() при timeMs=1000, memoryMb=48 | Умова 1000 <= 1000 істинна: перехід T5 виконано, стан CheckingOutput, stopTestTimer() викликано | T5 (межа: 1000 = 1000) |
| ТК-17 | Граничне значення [withinLimits]: timeMs на 1 мс менше ліміту (999 мс) | Граничне значення | Submission у стані RunningTests; problemA.timeLimitMs=1000, memoryLimitMb=256 | testExecuted() при timeMs=999, memoryMb=48 | Умова 999 <= 1000 істинна: перехід T5 виконано, стан CheckingOutput | T5 (межа - 1: 999 < 1000) |
| ТК-18 | Граничне значення [withinLimits]: timeMs на 1 мс більше ліміту (1001 мс) | Граничне значення | Submission у стані RunningTests; problemA.timeLimitMs=1000, memoryLimitMb=256 | testExecuted() при timeMs=1001, memoryMb=48 | Охоронна умова 1001 <= 1000 хибна: перехід T5 відхилено, стан не переходить у CheckingOutput (очікується T6 / TLE) | T5 (межа + 1: 1001 > 1000, хибна умова) |
| ТК-19 | Прихований шлях: пряме зарахування з черги Queued | Негативний (прихований шлях) | Submission у стані Queued | applyVerdict(Accepted) | Подію відхилено (порушення правила обходу перевірки); стан залишається Queued; updateScoreboard() не викликано | комірка Queued x applyVerdict(Accepted) |
| ТК-20 | Прихований шлях: Rejudge під час активного RunningTests | Негативний (прихований шлях) | Submission у стані Evaluating / RunningTests | markForRejudge() | Подію відхилено (захист від race condition); стан залишається RunningTests; clearPreviousTestResults() не викликано | комірка RunningTests x markForRejudge() |
| ТК-21 | Прихований шлях: пряме переведення Disqualified у Accepted | Негативний (прихований шлях) | Submission у стані Disqualified | applyVerdict(Accepted) | Подію відхилено (заборона ручного «відбілювання» без Rejudge); стан залишається Disqualified | комірка Disqualified x applyVerdict(Accepted) |
| ТК-22 | Прихований шлях: архівація призупиненого розв'язку Suspended | Негативний (прихований шлях) | Submission у стані Suspended (savedSubstate=RunningTests) | archive() | Подію відхилено (незавершена перевірка не архівується); стан залишається Suspended, savedSubstate збережено | комірка Suspended x archive() |
| ТК-23 | Прихований шлях: дискваліфікація під час Compiling | Негативний (прихований шлях) | Submission у стані Evaluating / Compiling | disqualify('plagiarism') | Подію відхилено (узгоджено з ЛР 6 Б і ЛР 7 EvaluationInProgressErr); стан залишається Compiling | комірка Compiling x disqualify() |
| ТК-24 | Внутрішній перехід: телеметрія ресурсів у RunningTests | Внутрішній перехід | Submission у стані Evaluating / RunningTests (таймер запущено) | reportResourceUsage(14, 12) | Стан RunningTests не змінюється; executionTimeMs=14, memoryUsedMb=12 оновлено; дії exit / stopTestTimer() та entry / startTestTimer() НЕ викликаються | I1 |

### 4.5. Матриця покриття «тест-кейс × перехід»

Позначка `✔` — перехід виконується в тест-кейсі; `○` — перевірено хибне значення охоронної умови переходу (перехід відхилено). Тести ТК-19–ТК-23 перевіряють приховані шляхи (порожні клітинки таблиці «стан × подія»).

| ТК | T1 | T2 | T3 | T4 | T5 | T6 | T7 | T8 | T9 | T10a | T10b | T10c | T11a | T11b | T11c | T12 | T13 | T14 | T15 | T16 | T17 | T18 | T19 | T20 | I1 |
|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| ТК-01 | ✔ | ✔ | ✔ |  | ✔ |  |  | ✔ |  |  |  |  |  |  |  |  |  |  |  |  |  | ✔ |  |  |  |
| ТК-02 | ✔ | ✔ |  | ✔ |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  | ✔ |  |  |
| ТК-03 | ✔ | ✔ | ✔ |  |  | ✔ |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  | ✔ |  |  |
| ТК-04 | ✔ | ✔ | ✔ |  | ✔ |  |  |  | ✔ |  |  |  |  |  |  |  |  |  |  |  |  |  | ✔ |  |  |
| ТК-05 | ✔ | ✔ | ✔ |  | ✔ |  | ✔ | ✔ |  |  |  |  |  |  |  |  |  |  |  |  |  | ✔ |  |  |  |
| ТК-06 | ✔ | ✔ | ✔ |  | ✔ |  |  | ✔ |  | ✔ |  |  | ✔ |  |  |  |  |  |  |  |  | ✔ |  |  |  |
| ТК-07 | ✔ | ✔ | ✔ |  | ✔ |  |  | ✔ |  |  | ✔ |  |  | ✔ |  |  |  |  |  |  |  | ✔ |  |  |  |
| ТК-08 | ✔ | ✔ | ✔ |  | ✔ |  |  | ✔ |  |  |  | ✔ |  |  | ✔ |  |  |  |  |  |  | ✔ |  |  |  |
| ТК-09 | ✔ | ✔ | ✔ |  | ✔ |  |  | ✔ |  |  |  |  |  |  |  | ✔ |  | ✔ |  |  |  | ✔ |  |  |  |
| ТК-10 | ✔ | ✔ | ✔ | ✔ | ✔ |  |  | ✔ |  |  |  |  |  |  |  |  | ✔ | ✔ |  |  |  | ✔ |  |  |  |
| ТК-11 | ✔ | ✔ | ✔ |  | ✔ |  |  | ✔ |  |  |  |  |  |  |  |  |  |  | ✔ |  |  |  |  | ✔ |  |
| ТК-12 | ✔ | ✔ |  | ✔ |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  | ✔ |  |  |  | ✔ |  |
| ТК-13 | ✔ | ✔ | ✔ |  | ✔ |  |  | ✔ |  |  |  |  |  |  |  |  |  | ✔ | ✔ |  | ✔ | ✔ |  |  |  |
| ТК-14 | ✔ | ✔ |  | ✔ |  |  |  |  |  | ✔ |  |  | ✔ |  |  |  |  |  |  |  |  |  | ✔ |  |  |
| ТК-15 | ✔ | ✔ | ✔ |  | ✔ | ✔ | ✔ |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  | ✔ |  |  |
| ТК-16 |  |  |  |  | ✔ |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |
| ТК-17 |  |  |  |  | ✔ |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |
| ТК-18 |  |  |  |  | ○ |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |
| ТК-19 |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |
| ТК-20 |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |
| ТК-21 |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |
| ТК-22 |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |
| ТК-23 |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |
| ТК-24 |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  |  | ✔ |

*Висновок за матрицею:* покрито **24 із 24 переходів** (`100%` All Transitions) та внутрішній перехід `I1`, забезпечено **15 тестових послідовностей** (`≥ V(G) = 15` із ЛР 9), 3 граничні значення для `[withinLimits]`, 5 негативних тестів прихованих шляхів і 1 тест внутрішнього переходу.

### 4.6. Сценарні тести з BPMN-моделі («Дано — Коли — Тоді»)

Шість сценарних тестів разом покривають **усі 12 виходів усіх 6 ексклюзивних шлюзів розгалуження** BPMN-моделі (`ca_XOR1`–`ca_XOR6`), паралельну синхронізацію (`ca_PG1`–`ca_PG2`), неперервний межовий таймер `15 с` та всі 5 потоків повідомлень (`m1`–`m5`):

```gherkin
Сценарій С-01: Успішна перевірка розв'язку (1 тест, таблиця не заморожена)
  Дано активний контест у статусі Running (maxSubmissionSizeKb = 64, мова cpp20) і задача з 1 тестом
  Коли учасник надсилає валідний розв'язок, SandboxRunner успішно компілює код,
       тест виконується за 14 мс без пауз пісочниці та проходить чекер
  Тоді збережено TestRunResult (Accepted), зафіксовано Submission [Accepted],
       оновлено публічний ScoreboardEntry, учасник отримав повідомлення про вердикт,
       попередження SLA не зафіксовано
  Покриває: XOR1 = так; XOR2 = так; XOR3 = так; XOR5 = ні; XOR6 = ні; PG1/PG2; m1, m3, m4, m5

Сценарій С-02: Кілька тестів із провалом TLE на тесті №2 при замороженій таблиці (sub402)
  Дано контест у статусі Frozen і задача problemA з 2 тестами (timeLimitMs = 1000)
  Коли тест №1 проходить за 14 мс, а на тесті №2 код виконується 1002 мс (TimeLimitExceeded)
  Тоді цикл зупиняється достроково (fail-fast), зафіксовано Submission [Rejected],
       оновлено лише закритий ScoreboardEntry жюрі (публічна таблиця не змінилась),
       учасник отримав повідомлення з вердиктом Rejected
  Покриває: XOR1 = так; XOR2 = так; XOR3 = так; XOR5 = так (після тесту 1) і XOR5 = ні (після тесту 2); XOR6 = так

Сценарій С-03: Тимчасова недоступність пісочниці з відновленням і спрацюванням SLA-таймера 15 с
  Дано валідний розв'язок успішно скомпільовано (suspendCount = 0, MAX_SUSPENDS = 3)
  Коли під час виконання тесту пісочниця тимчасово недоступна (1-ша пауза),
       сумарний час перевищує 15 с, після чого воркер відновлюється й завершує тест успішно
  Тоді межовий таймер 15 с паралельно фіксує попередження SLA, не перериваючи перевірку;
       після відновлення розв'язок отримує Accepted і оновлює публічний ScoreboardEntry
  Покриває: XOR3 = ні; XOR4 = ні (повтор); межовий таймер PT15S (неперервний)

Сценарій С-04: Ескалація адміністратору після вичерпання ліміту пауз пісочниці (BoundedSuspensions)
  Дано розв'язок скомпільовано, а пісочниця недоступна 3 рази поспіль (suspendCount = 3 = MAX_SUSPENDS)
  Коли при черговій спробі пісочниця знову недоступна
  Тоді цикл призупинень припиняється, створюється UserTask ескалації адміністратору,
       процес завершується подією «Ескальовано адміністратору» без нескінченного зациклення
  Покриває: XOR3 = ні; XOR4 = так (гарантований вихід із циклу, усунення Р3 з ЛР 8)

Сценарій С-05: Помилка компіляції коду в SandboxRunner
  Дано учасник надіслав валідний за розміром і мовою код із синтаксичною помилкою
  Коли SandboxRunner повертає повідомлення «Результат компіляції» зі статусом помилки
  Тоді цикл тестування пропускається, зберігається compilerLog і вердикт Rejected,
       оновлюється ScoreboardEntry (спроба) та учаснику надсилається сповіщення
  Покриває: XOR1 = так; XOR2 = ні; XOR_M1; XOR6 = ні

Сценарій С-06: Відхилення розв'язку на етапі валідації (UC08)
  Дано контест із maxSubmissionSizeKb = 64 або забороненою мовою програмування
  Коли учасник надсилає файл розміром 65 КБ
  Тоді Submission не створюється, до SandboxRunner запити не надсилаються,
       учасник отримує повідомлення «Помилка валідації» (m2), процес завершується подією «Відхилено при валідації»
  Покриває: XOR1 = ні; m1, m2
```

## 5. Перевірка відповідності вимогам завдання

| Вимога завдання ЛР 10 | Як виконано |
|---|---|
| ≥ 3 пули (один може бути згорнутим) або 2 пули з ≥ 2 доріжками | 3 пули (`Participant` згорнутий, `SandboxRunner`, `CodeArena`) + 2 доріжки (`Core API`, `JudgeWorker`) |
| ≥ 8 завдань ≥ 3 типів | 15 завдань 4 типів (`serviceTask`, `sendTask`, `userTask`, `task`) |
| Початкова, ≥ 2 кінцеві, подія повідомлення | 2 початкові події повідомлення, 5 кінцевих подій (2 з них — події повідомлення) |
| Проміжна подія і таймер | Проміжна подія повідомлення «Результат компіляції» + неперервний межовий таймер `15 с` (`PT15S`) |
| Паралельний шлюз, ≥ 2 XOR, цикл із гарантованим виходом | 2 AND-шлюзи (`ca_PG1`/`ca_PG2`), 8 XOR-шлюзів; два обмежені цикли (`ca_XOR4` через `MAX_SUSPENDS = 3` та `ca_XOR5` через скінченність `TestCase`) |
| ≥ 3 потоки повідомлень | 5 потоків повідомлень (`m1`–`m5`) строго між пулами |
| Файл `.bpmn` і зображення + таблиця узгодженості ≥ 5 рядків | `lab10_process.bpmn`, `lab10_bpmn.svg`; таблиця з 7 рядків (усунено Р3 і Р6 із ЛР 8) |
| Нумерація переходів, таблиця «стан × подія», покриття переходів і ≥ `V(G)` шляхів | `lab10_state_numbered.puml` (`T1`–`T20`, `I1`), таблиця `9 × 12`, ТК-01–ТК-15 (15 послідовностей = `V(G)` з ЛР 9, 24/24 переходів) |
| 3 граничні тести, ≥ 4 негативні тести, тест внутрішнього переходу | ТК-16–ТК-18 (`999 / 1000 / 1001 мс`), ТК-19–ТК-23 (5 прихованих шляхів), ТК-24 (`I1`) |
| ≥ 4 сценарні тести «Дано — Коли — Тоді», матриця покриття, ≥ 12 тестів у CSV | 6 сценаріїв `С-01`–`С-06` (усі 12 виходів XOR + таймер), матриця покриття (розд. 4.5), 24 тест-кейси в `lab10_test_cases.csv` |

## 6. Протокол використання ШІ

**Що запитувалося в ШІ:** згенерувати чернетку BPMN 2.0 XML для процесу перевірки розв'язку на основі ЛР 4 та початковий список тест-кейсів за діаграмою станів `Submission` із ЛР 5.

**Які дефекти виявлено в пропозиціях ШІ та як їх виправлено:**

| Дефект у чернетці ШІ | Категорія помилки | Як виправлено |
|---|---|---|
| Помістив `SandboxRunner` як третю доріжку всередині пулу `CodeArena` і провів потоки послідовності до `Participant` | Порушення семантики пулів і потоків BPMN 2.0 | Винесено `SandboxRunner` і `Participant` в окремі пули, взаємодію оформлено 5 потоками повідомлень `m1`–`m5` |
| У BPMN-файлі відсутня секція графічного розміщення `bpmndi:BPMNDiagram`, а цикл пауз `Suspended` не мав ліміту | Невалідний для редакторів XML і повторне порушення живучості Р3 | Згенеровано повну секцію `bpmndi` з єдиних координат для `.bpmn` і `.svg` та додано шлюз `ca_XOR4` з ескалацією після 3 пауз |
| Згенерував лише 8 «щасливих» тест-кейсів (менше за `V(G) = 15`), не розгорнув `T10`/`T11` на 3 підстани та пропустив приховані шляхи й граничні значення | Неповнота MBT-покриття | Побудовано повну таблицю «стан × подія» (`9 × 12`), 15 послідовностей (покриття 24/24 переходів і всіх 13 незалежних історично допустимих шляхів), 3 граничні, 5 негативних тестів та тест `I1` |
| У граничному тесті для `[withinLimits]` перевірив лише `500` і `1500 мс` без уточнення строгості нерівності (`<` чи `≤`) | Відсутність тесту на межі | Зафіксовано формулу `timeMs ≤ timeLimitMs` і замінено на класичну трійку `999 / 1000 / 1001 мс` |

## 7. Висновки

У межах Лабораторної роботи №10 побудовано стандартизовану BPMN 2.0 модель процесу «Приймання та перевірка розв'язку (`UC07`–`UC09`)» (`lab10_process.bpmn`, `lab10_bpmn.svg`), яка коректно розмежовує зовнішні пули (`Participant`, `SandboxRunner`) і внутрішні доріжки `CodeArena` (`Core API`, `JudgeWorker`), реалізує SLA-таймер `15 с` із ЛР 9 та структурно усуває проблему нескінченних призупинень (Р3 з ЛР 8) через шлюз ліміту пауз та ескалацію адміністратору.

Систематичне застосування MBT до діаграми станів `Submission` (ЛР 5) та BPMN-моделі дозволило виявити й уточнити нестрогість межі `[withinLimits]` (`≤`) і сформувати повний простежуваний набір із **24 тест-кейсів** у `lab10_test_cases.csv` (100% покриття 24 переходів та внутрішнього переходу `I1`, 15 послідовностей відповідно до `V(G) = 15`, 3 граничні тести та 5 тестів прихованих шляхів) і **6 Gherkin-сценаріїв**, що покривають усі 12 виходів ексклюзивних шлюзів. Ці артефакти безпосередньо готові до перетворення на автоматизовані тести в Лабораторній роботі №11.
