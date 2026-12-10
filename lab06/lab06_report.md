# Лабораторна робота №6. Побудова діаграм послідовності для ключових сценаріїв системи

**Студент:** Грицай Іван Вікторович, ІПЗ-23-5 · **Предметна область:** Платформа для змагань з програмування (`CodeArena`, див. [lab01](../lab01/lab01_report.md))

## 1. Мета

Побудувати UML-діаграми послідовності (Sequence Diagrams) для двох ключових взаємодоповнювальних сценаріїв платформи `CodeArena` із застосуванням синхронних і асинхронних повідомлень, повернень, активацій, самовиклику, створення та знищення тимчасового об'єкта, усіх комбінованих фрагментів (`alt`, `opt`, `loop`, `par`) і посилань `ref`, а також виконати наскрізну перевірку узгодженості з діаграмою класів (ЛР 2) та діаграмою станів `Submission` (ЛР 5).

## 2. Вихідні дані та обґрунтування вибору сценаріїв

Для моделювання обрано два ключові сценарії з Лабораторної роботи №1 ([lab01_report.md](../lab01/lab01_report.md)), які разом охоплюють обидві зовнішні системи (`SandboxRunner` і `PlagiarismEngine`) та повний спектр станів об'єкта `Submission`:

1. **Сценарій А — Подача та асинхронна перевірка розв'язку (`UC07`, `UC08`, `UC09`):** поєднує користувацький синхронний запит учасника з асинхронною оркестрацією перевірки між сервісами (`SubmissionService`, `JudgeOrchestrator`, `SandboxRunner`). Містить цикл прогону тестів `loop`, опційну повторну спробу при тимчасовій недоступності пісочниці (`Suspended` → `Evaluating[H]`), створення та знищення тимчасового контексту прогону `SandboxRun` на кожній ітерації та самовиклик завантаження тестів.
2. **Сценарій Б — Перевірка звіту антиплагіату та дискваліфікація розв'язку (`UC18`, `UC19`):** ініційований модератором користувацький сценарій із явним розгалуженням за станом об'єкта `Submission` (`alt`), опційним перерахунком турнірної таблиці `ScoreboardEntry` (`opt`), паралельними асинхронними сповіщеннями (`par`) та посиланням на аудит (`ref`).

## 3. Виконання

### 3.1. Відбір учасників і фрагментів

| Крок методики | Сценарій А: перевірка розв'язку (`UC07`–`UC09`) | Сценарій Б: антиплагіат і дискваліфікація (`UC18`–`UC19`) |
|---|---|---|
| **1–2. Ініціатор і межі** | Ініціатор — актор `Participant`. Початок — виклик `submitSolution(...)`; завершення — відхилення валідації або асинхронне сповіщення про фінальний вердикт (`Accepted`/`Rejected`) | Ініціатор — актор `Moderator`. Початок — виклик `inspectPlagiarismReport(...)`; завершення — підтвердження дискваліфікації, відмова через некоректний стан або позначення звіту як `Cleared` |
| **3. Учасники (лінії життя)** | `Participant` (актор), `SubmissionService`, `Submission`, `JudgeOrchestrator`, `SandboxRun` (тимчасовий), `<<external>> SandboxRunner` (6 ліній) | `Moderator` (актор), `FairnessService`, `PlagiarismReport`, `Submission`, `ScoreboardEntry`, `<<external>> PlagiarismEngine`, `Participant` (актор) (7 ліній) |
| **5. Комбіновані фрагменти** | `alt` (валідація; компіляція; ліміти; результат чекера), `opt` (перевірка після валідації; пауза/відновлення при `sandboxUnavailable`), `loop` (прогін по `TestCase` з fail-fast), `ref` (оновлення `ScoreboardEntry`) | `alt` (підтвердження й поріг схожості; розгалуження за станом `Submission`), `opt` (виключення з `ScoreboardEntry` лише для `Accepted`), `par` (сповіщення учасника та зворотний зв'язок у `PlagiarismEngine`), `ref` (запис `AuditLogEntry`) |
| **6. Тимчасові об'єкти** | `SandboxRun` — створюється (`<<create>>`) на початку кожної ітерації `loop` для ізоляції прогону тесту й знищується (`<<destroy>>`) після завершення ітерації | Тимчасових об'єктів немає (`AuditLogEntry` створюється всередині винесеного `ref`) |

### 3.2. Діаграма послідовності, сценарій А (`UC07`, `UC08`, `UC09`)

Файл: [lab06_seq_evaluation.puml](lab06_seq_evaluation.puml)

```plantuml
@startuml
title Сценарій А: подача та асинхронна перевірка розв'язку (UC07, UC08, UC09)
skinparam sequenceMessageAlign center

actor "Participant" as U
participant "SubmissionService" as SubSvc
participant "Submission" as Sub
participant "JudgeOrchestrator" as Orch
participant "SandboxRun" as Run
participant "<<external>>\nSandboxRunner" as Sandbox

U -> SubSvc : submitSolution(problem, sourceCode, language)
activate SubSvc
SubSvc -> Sub : validateConstraints(maxSizeKb, allowedLanguages)
activate Sub
Sub --> SubSvc : isValid
deactivate Sub

alt isValid == true
  SubSvc ->> Orch : enqueueSubmission(submissionId)
  SubSvc --> U : queued(submissionId)
else isValid == false
  SubSvc --> U : validationError(reason)
end
deactivate SubSvc

opt isValid == true
  activate Orch
  Orch -> Sub : startEvaluation()
  activate Sub
  Sub --> Orch : status = Compiling
  deactivate Sub

  Orch -> Orch : loadTestCasesAndChecker(problemId)

  Orch -> Sandbox : compile(sourceCode, language)
  activate Sandbox
  Sandbox --> Orch : compileResult
  deactivate Sandbox

  alt compileResult.ok == true
    Orch -> Sub : compilationSucceeded()
    activate Sub
    Sub --> Orch : status = RunningTests
    deactivate Sub

    loop є ще TestCase і перевірку не зупинено
      create Run
      Orch -> Run : <<create>>(submissionId, testCase)

      Orch -> Sandbox : executeTest(binary, testCase, limits)
      activate Sandbox
      Sandbox --> Orch : execResult
      deactivate Sandbox

      opt execResult == sandboxUnavailable
        Orch -> Sub : suspendEvaluation()
        activate Sub
        Sub --> Orch : status = Suspended
        deactivate Sub
        Orch -> Sub : resumeEvaluation()
        activate Sub
        Sub --> Orch : status = RunningTests (via H)
        deactivate Sub
        Orch -> Sandbox : executeTest(binary, testCase, limits)
        activate Sandbox
        Sandbox --> Orch : execResult
        deactivate Sandbox
      end

      Orch ->> Sub : reportResourceUsage(timeMs, memMb)

      alt execResult.withinLimits == true
        Orch -> Sub : testExecuted()
        activate Sub
        Sub --> Orch : status = CheckingOutput
        deactivate Sub

        Orch -> Sandbox : checkOutput(actual, expected, checkerType)
        activate Sandbox
        Sandbox --> Orch : outputValid
        deactivate Sandbox

        alt outputValid && hasMoreTests
          Orch -> Sub : checkPassed()
          activate Sub
          Sub --> Orch : status = RunningTests
          deactivate Sub
        else !outputValid
          Orch -> Sub : applyVerdict(Rejected, timeMs, memMb)
          activate Sub
          Sub --> Orch : status = Rejected
          deactivate Sub
        else !hasMoreTests && outputValid
          Orch -> Sub : applyVerdict(Accepted, maxTimeMs, maxMemMb)
          activate Sub
          Sub --> Orch : status = Accepted
          deactivate Sub
        end
      else limitOrRuntimeError
        Orch -> Sub : applyVerdict(Rejected, timeMs, memMb)
        activate Sub
        Sub --> Orch : status = Rejected
        deactivate Sub
      end

      Orch -> Run : <<destroy>>
      destroy Run
    end
  else compilationError
    Orch -> Sub : applyVerdict(Rejected, 0, 0)
    activate Sub
    Sub --> Orch : status = Rejected
    deactivate Sub
  end

  Orch ->> SubSvc : evaluationCompleted(submissionId, status)
  deactivate Orch

  activate SubSvc
  ref over SubSvc, Sub : Оновити ScoreboardEntry з урахуванням заморозки
  SubSvc ->> U : notifyVerdict(submissionId, status)
  deactivate SubSvc
end
@enduml
```

#### Як читати діаграму (сценарій А)
1. **Синхронна фаза приймання:** актор `Participant` надсилає розв'язок до `SubmissionService`, який синхронно викликає `Submission.validateConstraints(...)` (`UC08`). Якщо перевірку не пройдено, повертається `validationError(reason)`; якщо пройдено — сервіс асинхронно (`->>`) ставить завдання в чергу `JudgeOrchestrator` (`enqueueSubmission`) і одразу повертає клієнту `queued(submissionId)`.
2. **Підготовка та компіляція:** у межах асинхронної фази (`opt isValid == true`) `JudgeOrchestrator` переводить `Submission` у `Compiling` (`startEvaluation()`), самовикликом завантажує тестові набори та чекер (`loadTestCasesAndChecker`) і синхронно викликає компіляцію в зовнішній пісочниці `SandboxRunner`. У разі помилки компіляції фіксується `Rejected`.
3. **Цикл прогону тестів і відмовостійкість:** при успішній компіляції (`compilationSucceeded()`) запускається фрагмент `loop` по `TestCase`. На кожній ітерації оркестратор створює тимчасовий контекст `SandboxRun` (`<<create>>`) і запускає тест у `SandboxRunner`. Якщо пісочниця тимчасово недоступна (`opt execResult == sandboxUnavailable`), `Submission` призупиняється (`suspendEvaluation()` → `Suspended`) і відновлюється через історію (`resumeEvaluation()` → `RunningTests`), після чого тест повторюється. Далі асинхронно передається телеметрія `reportResourceUsage(...)`, перевіряються ліміти (`testExecuted()`) і вивід чекером (`checkOutput`), після чого `alt` переводить сабміт на наступний тест (`checkPassed()`) або фіксує фінальний вердикт (`applyVerdict`). Наприкінці кожної ітерації `SandboxRun` знищується (`<<destroy>>`).
4. **Завершення:** `JudgeOrchestrator` асинхронно повідомляє `SubmissionService` (`evaluationCompleted`), який виконує винесену під-взаємодію `ref` (оновлення `ScoreboardEntry` з урахуванням заморозки) та асинхронно сповіщає `Participant` (`notifyVerdict`).

### 3.3. Діаграма послідовності, сценарій Б (`UC18`, `UC19`)

Файл: [lab06_seq_moderation.puml](lab06_seq_moderation.puml)

```plantuml
@startuml
title Сценарій Б: перевірка звіту антиплагіату та дискваліфікація (UC18, UC19)
skinparam sequenceMessageAlign center

actor "Moderator" as Mod
participant "FairnessService" as FairSvc
participant "PlagiarismReport" as Rep
participant "Submission" as Sub
participant "ScoreboardEntry" as Score
participant "<<external>>\nPlagiarismEngine" as Plag
actor "Participant" as Part

Mod -> FairSvc : inspectPlagiarismReport(reportId, confirmed, reason)
activate FairSvc

FairSvc -> Rep : exceedsThreshold(similarityThreshold)
activate Rep
Rep --> FairSvc : aboveThreshold
deactivate Rep

alt confirmed == true && aboveThreshold == true
  FairSvc -> Sub : getStatus()
  activate Sub
  Sub --> FairSvc : currentStatus
  deactivate Sub

  alt currentStatus == Accepted або Rejected
    FairSvc -> Rep : confirmViolation(reason)
    activate Rep
    Rep --> FairSvc : status = Confirmed
    deactivate Rep

    FairSvc -> Sub : disqualify(reason)
    activate Sub
    Sub --> FairSvc : status = Disqualified
    deactivate Sub

    opt currentStatus == Accepted
      FairSvc -> Score : excludeSubmission(submissionId)
      activate Score
      Score --> FairSvc : scoreboardUpdated
      deactivate Score
    end

    ref over FairSvc, Rep, Sub : Зафіксувати AuditLogEntry (Auditable)

    par
      FairSvc ->> Part : notifyDisqualification(submissionId, reason)
    else
      FairSvc ->> Plag : recordModerationFeedback(reportId, Confirmed)
    end

    FairSvc --> Mod : violationConfirmed(submissionId)
  else currentStatus == Queued, Evaluating, Suspended, Rejudging або Disqualified
    FairSvc --> Mod : rejectDisqualification("Недопустимий стан розв'язку")
  end
else confirmed == false або aboveThreshold == false
  FairSvc -> Rep : markCleared(reason)
  activate Rep
  Rep --> FairSvc : status = Cleared
  deactivate Rep
  FairSvc --> Mod : reportCleared(reportId)
end

deactivate FairSvc
@enduml
```

#### Як читати діаграму (сценарій Б)
1. **Перевірка порогу:** актор `Moderator` передає рішення щодо звіту антиплагіату до `FairnessService`, який синхронно перевіряє `PlagiarismReport.exceedsThreshold(...)`.
2. **Розгалуження за рішенням і станом `Submission`:** якщо порушення не підтверджене або не перевищує поріг, звіт переводиться у `Cleared` (`markCleared`), і модератор отримує підтвердження. Якщо порушення підтверджене, `FairnessService` запитує поточний стан розв'язку (`Submission.getStatus()`).
3. **Застосування бізнес-правила станів (`alt`):**
   - у станах `Accepted` або `Rejected` звіт підтверджується (`confirmViolation`), розв'язок дискваліфікується (`disqualify`), і лише за умови `opt currentStatus == Accepted` викликається `ScoreboardEntry.excludeSubmission(...)`, оскільки відхилені розв'язки не дають вирішеної задачі в таблиці. Далі під-взаємодія `ref` фіксує незмінний запис `AuditLogEntry` для `Auditable`-сутностей, а блок `par` паралельно й асинхронно сповіщає учасника (`notifyDisqualification`) та надсилає зворотний зв'язок у зовнішній `PlagiarismEngine` (`recordModerationFeedback`);
   - у незавершених або вже дискваліфікованому станах (`Queued`, `Evaluating`, `Suspended`, `Rejudging`, `Disqualified`) сервіс повертає модератору відмову `rejectDisqualification(...)`.

### 3.4. Таблиця простежуваності до діаграми класів (ЛР 2)

| Повідомлення на діаграмах ЛР 6 | Отримувач | Відповідник у діаграмі класів ЛР 2 (`lab02_classes.puml`) | Висновок / статус |
|---|---|---|---|
| `validateConstraints(maxSizeKb, allowedLanguages)` | `Submission` | `Submission.validateConstraints(maxSizeKb, allowedLanguages): boolean` | **Є, збігається** |
| `startEvaluation()` | `Submission` | `Submission.startEvaluation(): void` | **Є, збігається** |
| `applyVerdict(status, timeMs, memMb)` | `Submission` | `Submission.applyVerdict(status, timeMs, memoryMb): void` | **Є, збігається** |
| `disqualify(reason)` | `Submission` | `Submission.disqualify(reason: String): void` | **Є, збігається** |
| `exceedsThreshold(similarityThreshold)` | `PlagiarismReport` | `PlagiarismReport.exceedsThreshold(threshold: double): boolean` | **Є, збігається** |
| `confirmViolation(reason)`, `markCleared(reason)` | `PlagiarismReport` | `PlagiarismReport.confirmViolation(comment)`, `markCleared(comment)` | **Є, збігається** |
| `excludeSubmission(submissionId)` | `ScoreboardEntry` | `ScoreboardEntry.excludeSubmission(submissionId: String): void` | **Є, збігається** |
| `getStatus()` | `Submission` | Метод відсутній (є приватний атрибут `- status: SubmissionStatus`) | **Потребує додавання до класу `Submission`:** `+ getStatus(): SubmissionStatus` |
| `compilationSucceeded()`, `testExecuted()`, `checkPassed()`, `reportResourceUsage()`, `suspendEvaluation()`, `resumeEvaluation()` | `Submission` | Уточнюючі події переходу станів (виявлені в ЛР 5, відсутні в `lab02_classes.puml`) | **Потребують додавання до `Submission` під час кодогенерації (ЛР 11)**; зафіксовані в `glossary.md` |
| `<<create>>`, `<<destroy>>` | `SandboxRun` | Клас `SandboxRun` відсутній у ЛР 2 | **Потребує додавання як тимчасовий допоміжний клас** прогону одного тесту (зафіксовано в `glossary.md`) |
| `submitSolution(...)`, `evaluationCompleted(...)` | `SubmissionService` | Керівний сервіс (компонент ЛР 3; у ЛР 2 доменний метод є в `Participant.submitSolution`) | **Архітектурний сервіс із ЛР 3** (`ISubmissionApi`), делегує операції доменним класам |
| `enqueueSubmission(...)`, `loadTestCasesAndChecker(...)` | `JudgeOrchestrator` | Керівний воркер (компонент ЛР 3) | **Архітектурний сервіс із ЛР 3**, оркеструє `Submission` і `SandboxRunner` |
| `inspectPlagiarismReport(...)` | `FairnessService` | Керівний сервіс (компонент ЛР 3; у ЛР 2 дія є в `Moderator.inspectPlagiarismReport`) | **Архітектурний сервіс із ЛР 3** (`IFairnessApi`), делегує виклики `PlagiarismReport`, `Submission`, `ScoreboardEntry` |
| `compile(...)`, `executeTest(...)`, `checkOutput(...)` | `SandboxRunner` | Зовнішня система (`<<external>>`, ЛР 1 і ЛР 3 `ISandboxApi`) | Узгоджено з контрактом `ISandboxApi` (ЛР 3) |
| `recordModerationFeedback(...)` | `PlagiarismEngine` | Зовнішня система (`<<external>>`, ЛР 1 і ЛР 3 `IPlagiarismApi`) | **Потребує розширення контракту `IPlagiarismApi`** для передачі підтверджених кейсів |

### 3.5. Звірка з діаграмою станів `Submission` (ЛР 5)

| Подія / реакція `Submission` у ЛР 6 | Подія та перехід у діаграмі станів ЛР 5 (`lab05_state.puml`) | Висновок і план усунення розбіжностей |
|---|---|---|
| `validateConstraints(...)` → `queued` (Сцен. А) | Передумова створення: `[*]` → `Queued` | **Узгоджено** |
| `startEvaluation()` (Сцен. А) | `Queued` → `Evaluating / Compiling` | **Узгоджено** |
| `compilationSucceeded()` (Сцен. А) | `Compiling` → `RunningTests` | **Узгоджено** |
| `suspendEvaluation()` → `resumeEvaluation()` при `sandboxUnavailable` (Сцен. А) | `Evaluating` → `Suspended` → `Evaluating[H]` (`RunningTests`) | **Часткова розбіжність №1:** у Сценарії А після відновлення виконується повторний запуск `executeTest`, але якщо пісочниця залишається недоступною після вичерпання ліміту спроб, у ЛР 5 немає вихідного переходу зі стану `Suspended` (об'єкт може зависнути). **План:** додати в ЛР 5 перехід `Suspended --> Queued : requeue() [maxRetriesExceeded]`. |
| `reportResourceUsage(timeMs, memMb)` (Сцен. А) | Внутрішній перехід у `RunningTests` без виклику `entry`/`exit` | **Узгоджено** |
| `testExecuted()` → `checkPassed()` / `applyVerdict(...)` (Сцен. А) | `RunningTests` → `CheckingOutput` → `RunningTests` / `Accepted` / `Rejected` | **Узгоджено**, усі охоронні умови (`withinLimits`, `hasMoreTests`, `outputValid`) збігаються |
| `ref : Оновити ScoreboardEntry` та `notifyVerdict` після обох вердиктів (Сцен. А) | У ЛР 5 `Accepted` має лише `entry / updateScoreboard()`, а `Rejected` — лише `entry / notifyParticipant()` | **Розбіжність №2:** у реальному раунді ICPC і `Accepted`, і `Rejected` потребують сповіщення учасника та обліку спроби в `ScoreboardEntry` (штраф за невдалу спробу). **План:** уніфікувати `entry`-дії для `Accepted` і `Rejected` у ЛР 5 (`updateScoreboard()` + `notifyParticipant()`). |
| `disqualify(reason)` у гілці `Accepted` / `Rejected` (Сцен. Б) | `Accepted` → `Disqualified`, `Rejected` → `Disqualified` | **Узгоджено** |
| Відмова дискваліфікації в `Queued`, `Evaluating`, `Suspended`, `Rejudging`, `Disqualified` (Сцен. Б) | Переходи `disqualify(reason)` із цих станів у ЛР 5 відсутні | **Узгоджено** — структурна заборона ЛР 5 прямо відображена в `alt` Сценарію Б |

### 3.6. Перевірка відповідності вимогам завдання

| Вимога завдання ЛР 6 | Як виконано в комплекті діаграм |
|---|---|
| 2–3 ключові сценарії (цикл/повтори + розгалуження за станом) | 2 сценарії: А (`UC07`–`UC09`, цикл `loop` + повтор при `sandboxUnavailable`) і Б (`UC18`–`UC19`, розгалуження `alt` за `Submission.status`) |
| ≥ 3 лінії життя в кожній діаграмі, є актор / зовнішній учасник | А: 6 ліній (актор `Participant`, зовнішній `SandboxRunner`); Б: 7 ліній (актори `Moderator`, `Participant`, зовнішній `PlagiarismEngine`) |
| Синхронні (`->`) + повернення (`-->`) та асинхронні (`->>`) повідомлення | А: синхронні виклики + повернення, асинхронні `enqueueSubmission`, `reportResourceUsage`, `evaluationCompleted`, `notifyVerdict`; Б: синхронні виклики + повернення, асинхронні `notifyDisqualification`, `recordModerationFeedback` |
| Щонайменше один самовиклик | Сценарій А: `Orch -> Orch : loadTestCasesAndChecker(problemId)` |
| Створення та знищення тимчасового об'єкта | Сценарій А: `SandboxRun` (`create Run` / `<<create>>` та `<<destroy>>` / `destroy Run` у межах `loop`) |
| Усі 4 фрагменти: `alt`, `opt`, `loop`, `par` з умовами | `alt` (А, Б), `opt` (А, Б), `loop` (А), `par` (Б) |
| Посилання `ref` | А: `ref over SubSvc, Sub` (оновлення `ScoreboardEntry`); Б: `ref over FairSvc, Rep, Sub` (фіксація `AuditLogEntry`) |
| Активації (`activate`/`deactivate`) | Збалансовано показано для всіх сервісів, доменних об'єктів і зовнішніх систем під час виконання викликів |
| Таблиця простежуваності (ЛР 2) та звірка зі станами (ЛР 5) | Розділи 3.4 та 3.5 |

## 4. Узгодженість з попередніми лабами

| Елемент | Де вже є | Що змінилося / виявлено |
|---|---|---|
| Сценарії `UC07`–`UC09` та `UC18`–`UC19` | `lab01/lab01_report.md`, `lab04/lab04_activity.puml` | Деталізовано на рівні обміну повідомленнями між конкретними сервісами, об'єктами та зовнішніми системами |
| Класи `Submission`, `PlagiarismReport`, `ScoreboardEntry` | `lab02/lab02_classes.puml`, `glossary.md` | Підтверджено 7 методів ЛР 2; виявлено потребу в `Submission.getStatus()` та тимчасовому об'єкті `SandboxRun` — зафіксовано в `glossary.md` для ЛР 11 без зміни зданої `lab02/` |
| Компоненти `SubmissionService`, `JudgeOrchestrator`, `FairnessService`, `SandboxRunner`, `PlagiarismEngine` | `lab03/lab03_components.puml`, `glossary.md` | Використані точно за назвами ЛР 3; виявлено розширення контракту `IPlagiarismApi` методом `recordModerationFeedback` |
| Автомат станів `Submission` | `lab05/lab05_state.puml` | Підтверджено основні переходи та заборони; виявлено 2 конкретні розбіжності (`Suspended` при вичерпанні ретраїв та симетричність `entry`-дій у `Accepted`/`Rejected`) |

## 5. Протокол використання ШІ

**Що запитувалося в ШІ:** після самостійного визначення меж двох сценаріїв, списку учасників і набору фрагментів (кроки 1–6 методики) оформити PlantUML-код обох діаграм послідовності та перевірити збалансованість активацій (`activate`/`deactivate`).

**Що запропонував ШІ (чернетка):** початковий варіант Сценарію А мав незбалансовану активацію `SubmissionService` усередині гілок `alt`, викликав `executeTest` без повторного запуску після `resumeEvaluation()`, а в Сценарії Б використав `par` для послідовно залежних кроків `disqualify()` та `excludeSubmission()` і дублював повідомлення модератору (`->> Mod` + `--> Mod`).

**Що виправлено після власної перевірки (крок 8 методики):**

| Проблема в чернетці ШІ | Що виправлено у фінальних діаграмах | Обґрунтування |
|---|---|---|
| Незбалансовані `activate`/`deactivate` `SubmissionService` через межу `alt` | Завершено синхронну HTTP-активацію `SubmissionService` одразу після `alt` валідації, а асинхронний цикл перевірки винесено в `opt isValid == true` | Виключає помилки рендерингу активацій і чітко відокремлює синхронний запит від асинхронного воркера |
| Відсутній повторний виклик `executeTest` після `resumeEvaluation()` при `sandboxUnavailable` | Додано повторний синхронний виклик `SandboxRunner.executeTest(...)` усередині `opt execResult == sandboxUnavailable` | Після відновлення з `Suspended` у `RunningTests` тест має бути реально виконаний перед передачею на чекер |
| `par` у Сценарії Б містив залежні операції (`disqualify` і `excludeSubmission`) та дублював сигнал до `Moderator` | `excludeSubmission` винесено в послідовний `opt currentStatus == Accepted` після `disqualify`, а в `par` залишено справді незалежні асинхронні виклики (`Participant` та `PlagiarismEngine`) | `par` допустимий лише для дій, порядок виконання яких не впливає на коректність |
| Невідповідність імен методів (`checkLimits()` замість `validateConstraints()`, `banSubmission()` замість `disqualify()`) | Усі імена приведено до точних сигнатур із `lab02_classes.puml`, а справді відсутні методи (`getStatus()`, `SandboxRun`) занесено до таблиці простежуваності | Забезпечує трасованість до ЛР 2 і чесне виявлення прогалин моделі |

## 6. Висновки

Для платформи `CodeArena` побудовано дві взаємодоповнювальні діаграми послідовності: технічно-користувацький сценарій асинхронної перевірки розв'язку (`UC07`–`UC09`, 6 ліній життя) та сценарій модерації антиплагіату й дискваліфікації (`UC18`–`UC19`, 7 ліній життя). Комплект охоплює синхронні виклики з поверненнями, асинхронні сигнали, активації, самовиклик `loadTestCasesAndChecker()`, створення й знищення тимчасового об'єкта `SandboxRun` у межах циклу, усі чотири комбіновані фрагменти (`alt`, `opt`, `loop`, `par`) та два посилання `ref`.

Головну практичну цінність дала перехресна перевірка з ЛР 2 та ЛР 5: таблиця простежуваності виявила відсутній геттер `Submission.getStatus()`, тимчасовий клас `SandboxRun` і розширення контракту `IPlagiarismApi`, а звірка з діаграмою станів `Submission` підсвітила дві конкретні прогалини — відсутність виходу зі стану `Suspended` при вичерпанні повторних спроб та несиметричність дій `entry` для `Accepted` і `Rejected`. Усі уточнення зафіксовано в `glossary.md` для наступних етапів формальної специфікації та кодогенерації (ЛР 7–11).
