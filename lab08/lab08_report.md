# Лабораторна робота №8. Формальна специфікація та верифікація моделі в Alloy

**Студент:** Грицай Іван Вікторович, ІПЗ-23-5 · **Предметна область:** Платформа для змагань з програмування (`CodeArena`, див. [lab01](../lab01/lab01_report.md))

## 1. Мета

Побудувати статичну та динамічну моделі критичного фрагмента платформи `CodeArena` мовою **Alloy 6**, верифікувати структурні обмеження, властивості безпеки, досяжності та живучості (із припущеннями справедливості), провести мутаційний експеримент для підтвердження чутливості перевірки безпеки та скласти зведений звіт узгодженості моделей попередніх лабораторних робіт (ЛР 1–7).

## 2. Обраний фрагмент та зв'язок із попередніми роботами

Для верифікації обрано наскрізний фрагмент платформи `CodeArena`, який поєднує три попередні ключові моделі:
- **Частина А (статична структура, [lab08_static.als](lab08_static.als)):** охоплює 11 сигнатур діаграми класів [lab02_classes.puml](../lab02/lab02_classes.puml) (`ContestStatus` із 5 значеннями, абстрактний `Competitor` із підсигнатурами `Participant` і `Team`, `Contest`, `Problem`, `TestCase`, `ScoreboardEntry`, `Submission`, `TestRunResult`, `Appeal`). Атрибути, що не впливають на структурні інваріанти (назви, умови задач, часові мітки), свідомо абстраговані.
- **Частина Б (динамічна поведінка, [lab08_dynamic.als](lab08_dynamic.als)):** переносить у Alloy 6 підсистему `JudgeSystem` із Z-специфікації [lab07_spec_z.txt](../lab07/lab07_spec_z.txt) та повний автомат станів `Submission` із [lab05_state.puml](../lab05/lab05_state.puml) (9 станів включно з `Evaluating` і відновленням через історію `Evaluating[H]`), доповнений операціями життєвого циклу `Contest` та `Appeal`.

## 3. Частина А: статична модель

### 3.1. Код статичної моделі

Файл: [lab08_static.als](lab08_static.als)

```alloy
-- Лабораторна робота №8. Частина А: статична модель за діаграмою класів Лаб. №2 (CodeArena).
-- Ідентифікатори узгоджено з glossary.md (латиниця, без апострофів).
module codearena_structure

abstract sig ContestStatus {}
one sig Draft, Scheduled, Running, Frozen, Finished extends ContestStatus {}

abstract sig Competitor {}
sig Participant extends Competitor {}
sig Team extends Competitor {
  members: some Participant,
  captain: one Participant,
  contest: one Contest
}

sig Contest {
  status:   one ContestStatus,
  problems: set Problem,
  entries:  set ScoreboardEntry
}

sig Problem {
  testCases: set TestCase
}
sig TestCase {}

sig ScoreboardEntry {
  competitor: one Competitor
}

sig Submission {
  author:  one Participant,
  team:    lone Team,
  contest: lone Contest,
  problem: one Problem,
  results: set TestRunResult
}
sig TestRunResult {
  testCase: one TestCase
}
sig Appeal {
  submission: one Submission
}

-- Множинності, які не виражаються полем однієї сигнатури
fact TestCaseComposition {          -- Problem "1" *-- "0..*" TestCase
  all tc: TestCase | one testCases.tc
}
fact ScoreboardEntryComposition {   -- Contest "1" *-- "0..*" ScoreboardEntry
  all e: ScoreboardEntry | one entries.e
}
fact TestRunResultComposition {     -- Submission "1" *-- "0..*" TestRunResult
  all r: TestRunResult | one results.r
}
fact OneAppealPerSubmission {       -- Submission "1" -- "0..1" Appeal
  all s: Submission | lone submission.s
}

-- Бізнес-правила предметної області
fact TeamSizeAndCaptain {           -- Team "0..*" o-- "1..3" Participant + капітан є учасником команди
  all t: Team | #t.members >= 1 and #t.members <= 3 and t.captain in t.members
}
fact SubmissionProblemInContest {   -- задача контестного сабміту належить цьому контесту
  all s: Submission | some s.contest implies s.problem in s.contest.problems
}
fact ResultTestCaseMatchesProblem { -- кожен TestRunResult посилається на тест своєї задачі
  all s: Submission, r: s.results | r.testCase in s.problem.testCases
}

pred showContestSubmission {
  some c: Contest, s: Submission |
    c.status = Running and s.contest = c and #s.results = 2 and some submission.s
}
run showContestSubmission for 3 expect 1

pred showTeamContest {
  some t: Team, s: Submission |
    #t.members = 2 and s.team = t and s.contest = t.contest
}
run showTeamContest for 3 expect 1

-- Т1: тестовий набір не може належати двом задачам одночасно (випливає з композиції)
assert NoSharedTestCase {
  all disj p1, p2: Problem | no p1.testCases & p2.testCases
}
check NoSharedTestCase for 5 expect 0

-- Т2: один конкурсант не може мати два рядки ScoreboardEntry в одному контесті
assert UniqueCompetitorInScoreboard {
  all c: Contest | all disj e1, e2: c.entries | e1.competitor != e2.competitor
}
check UniqueCompetitorInScoreboard for 5 expect 1  -- КОНТРПРИКЛАД: правила унікальності немає в Лаб. №2

-- Т3: рядок турнірної таблиці не може належати двом контестам одночасно (випливає з композиції)
assert NoSharedScoreboardEntry {
  all disj c1, c2: Contest | no c1.entries & c2.entries
}
check NoSharedScoreboardEntry for 5 expect 0

-- С1 (валідація): чи дозволяє модель учаснику входити до двох різних команд в одному контесті
run ParticipantInTwoTeamsOfSameContest {
  some c: Contest, p: Participant, disj t1, t2: Team |
    t1.contest = c and t2.contest = c and p in t1.members and p in t2.members
} for 3 expect 1  -- ЕКЗЕМПЛЯР ЗНАЙДЕНО: Лаб. №2 не забороняє подвійне членство в одному раунді
```

**Особливості побудови:**
- Використано всі 4 множинності Alloy: `one` (`captain`, `status`, `author`, `problem`, `competitor`, `testCase`, `submission`), `lone` (`team`, `contest` у `Submission`), `some` (`members` у `Team`) та `set` (`problems`, `entries`, `testCases`, `results`).
- Множинності, які неможливо виразити полем однієї сигнатури («1» з боку цілого в композиціях `Problem *-- TestCase`, `Contest *-- ScoreboardEntry`, `Submission *-- TestRunResult` і `0..1` для `Appeal` на один `Submission`), записано окремими фактами (`TestCaseComposition`, `ScoreboardEntryComposition`, `TestRunResultComposition`, `OneAppealPerSubmission`).
- Додано три доменні факти (`TeamSizeAndCaptain`, `SubmissionProblemInContest`, `ResultTestCaseMatchesProblem`).

### 3.2. Результати перевірок статичної моделі

| № | Команда | Межа | Очікуваний / перевірений результат | Висновок |
|---|---|---|---|---|
| А1 | `run showContestSubmission` | 3 | Екземпляр знайдено (`expect 1`) | Модель здійсненна: контестний розв'язок із двома результатами тестів та апеляцією задовольняє всі факти |
| А2 | `run showTeamContest` | 3 | Екземпляр знайдено (`expect 1`) | Командна подача від команди з 2 учасників та капітаном коректно реалізується |
| Т1 | `check NoSharedTestCase` | 5 | Контрприкладу немає (`expect 0`) | Композиція `Problem *-- TestCase` виражена коректно |
| Т2 | `check UniqueCompetitorInScoreboard` | 5 (і 2) | **Контрприклад (`expect 1`)** | Діаграма класів ЛР 2 дозволяє два рядки рейтингу одного конкурсанта в одному контесті (див. 3.3) |
| Т3 | `check NoSharedScoreboardEntry` | 5 | Контрприкладу немає (`expect 0`) | Композиція `Contest *-- ScoreboardEntry` виражена коректно |
| С1 | `run ParticipantInTwoTeamsOfSameContest` | 3 | **Екземпляр знайдено (`expect 1`)** | Валідаційна знахідка: модель дозволяє учаснику входити у дві команди одного контесту (див. 3.3) |

### 3.3. Аналіз контрприкладу та валідаційної знахідки

#### Контрприклад до твердження Т2 (`UniqueCompetitorInScoreboard`)

У межі 2 знаходиться мінімальний контрприклад: один контест `Contest0` у статусі `Running` містить два різні рядки `ScoreboardEntry0` та `ScoreboardEntry1`, які обидва посилаються на одного й того самого учасника `Participant0`. Усі факти моделі виконані (`ScoreboardEntryComposition` вимагає лише, щоб кожен рядок належав одному контесту, але не забороняє дублювання конкурсанта).

Файл візуалізації: [lab08_ce_static.puml](lab08_ce_static.puml)

```plantuml
@startuml
title check UniqueCompetitorInScoreboard for 2 — знайдено контрприклад
skinparam defaultFontName "DejaVu Sans"

object "Contest0" as C0 #E3EEFB {
  status = Running
}
object "ScoreboardEntry0" as E0 #FFF4D6
object "ScoreboardEntry1" as E1 #FFF4D6
object "Participant0" as P0 #FDE2E2

C0 --> E0 : entries
C0 --> E1 : entries
E0 -[#C0392B,bold]-> P0 : <color:#C0392B>competitor</color>
E1 -[#C0392B,bold]-> P0 : <color:#C0392B>competitor</color>

legend bottom
  <color:#C0392B>**Порушення:**</color> два різні рядки ScoreboardEntry одного контесту посилаються на одного Participant0
endlegend
@enduml
```

**Рішення:** дефект **моделі ЛР 2**, а не твердження. У бізнесі `CodeArena` кожен конкурсант може мати щонайбільше один рядок рейтингу в конкретному контесті. Пропозиція: додати до `Contest` OCL-інваріант `inv: self.entries->isUnique(e | e.competitor)` (та унікальний індекс `(contest_id, competitor_id)` у БД в ЛР 11), а в Alloy — факт `all c: Contest | all disj e1, e2: c.entries | e1.competitor != e2.competitor`.

#### Валідаційна знахідка С1 (`ParticipantInTwoTeamsOfSameContest`)

Команда `run ParticipantInTwoTeamsOfSameContest for 3 expect 1` знаходить допустимий за діаграмою класів ЛР 2 екземпляр, у якому один `Participant0` є членом (і навіть капітаном) двох різних команд `Team0` і `Team1`, зареєстрованих на один і той самий `Contest0`. Оскільки в ЛР 2 зв'язок `Team "0..*" o-- "1..3" Participant` дозволяв одному учаснику входити до різних команд *у різних контестах*, відсутність міжсутнісного обмеження ненавмисно дозволила подвійну участь *в одному контесті*.

**Рішення:** питання до замовника, яке в спортивному програмуванні (ICPC) має однозначну відповідь — **заборонити**. Потрібно додати інваріант унікальності участі: `all disj t1, t2: Team | t1.contest = t2.contest implies no (t1.members & t2.members)`.

## 4. Частина Б: динамічна модель (Alloy 6)

### 4.1. Код динамічної моделі

Файл: [lab08_dynamic.als](lab08_dynamic.als)

```alloy
-- Лабораторна робота №8. Частина Б: динамічна модель підсистеми JudgeSystem (Alloy 6).
-- Джерела: діаграма станів Submission (Лаб. №5), Z-специфікація JudgeSystem (Лаб. №7).
-- Для діапазону 1..64 використано 8 Int (-128..127), щоб уникнути переповнення 4/7-бітного Int.
module judge_system

abstract sig SubmissionStatus {}
one sig Queued, Compiling, RunningTests, CheckingOutput,
        Suspended, Accepted, Rejected, Rejudging, Disqualified extends SubmissionStatus {}

abstract sig ContestStatus {}
one sig Draft, Scheduled, Running, Frozen, Finished extends ContestStatus {}

abstract sig AppealStatus {}
one sig AppealOpen, AppealApproved, AppealRejected extends AppealStatus {}

fun evaluating: set SubmissionStatus { Compiling + RunningTests + CheckingOutput }
fun acceptingContests: set ContestStatus { Running + Frozen }
fun startedContests: set ContestStatus { Running + Frozen + Finished }
fun appealableVerdicts: set SubmissionStatus { Rejected + Disqualified }
fun finalVerdicts: set SubmissionStatus { Accepted + Rejected + Disqualified }
fun MAX_CODE_SIZE_KB: Int { 64 }

sig Contest {
  maxSize: one Int,
  var cStatus: one ContestStatus
}

sig Submission {
  codeSize: one Int,
  var sStatus: lone SubmissionStatus,
  var sContest: lone Contest,
  var savedSubstate: lone SubmissionStatus
}

sig Appeal {
  var appealOf: lone Submission,
  var aStatus: lone AppealStatus
}

fact CodeSizeRange {
  all c: Contest | c.maxSize >= 1 and c.maxSize <= MAX_CODE_SIZE_KB
  all s: Submission | s.codeSize >= 1 and s.codeSize <= MAX_CODE_SIZE_KB
}

-- Інваріант схеми JudgeSystem (Лаб. №7), рядок за рядком
pred Invariant {
  -- I1: dom subContest ⊆ dom subStatus
  all s: Submission | some s.sContest implies some s.sStatus
  -- I2: ran subContest ⊆ startedContests (Draft/Scheduled не мають сабмітів)
  Submission.sContest.cStatus in startedContests
  -- I3: dom appealStatus = dom appealOf
  all a: Appeal | (some a.aStatus) iff (some a.appealOf)
  -- I4: appealOf — часткова ін'єкція (на один розв'язок — не більше однієї апеляції)
  all s: Submission | lone appealOf.s
  -- I5: ran appealOf ⊆ dom subStatus
  all a: Appeal | some a.appealOf implies some a.appealOf.sStatus
  -- I6: відкрита апеляція існує лише для Rejected або Disqualified
  all a: Appeal | a.aStatus = AppealOpen implies (some a.appealOf.sStatus and a.appealOf.sStatus in appealableVerdicts)
  -- I7: контрольна точка Evaluating[H] існує тоді й лише тоді, коли статус — Suspended
  all s: Submission | (some s.savedSubstate) iff s.sStatus = Suspended
  -- I8: збережений підстан належить evaluating
  Submission.savedSubstate in evaluating
}

fact Init {
  all c: Contest | c.cStatus in Draft + Running
  no sStatus
  no sContest
  no savedSubstate
  no appealOf
  no aStatus
}

-- Допоміжні предикати рамки
pred setSubStatus[s: Submission, st: SubmissionStatus] {
  sStatus' = sStatus ++ s -> st
}
pred unchangedContestAndAppeals {
  cStatus' = cStatus
  sContest' = sContest
  appealOf' = appealOf
  aStatus' = aStatus
}
pred unchangedSubmissionsAndAppeals {
  sStatus' = sStatus
  sContest' = sContest
  savedSubstate' = savedSubstate
  appealOf' = appealOf
  aStatus' = aStatus
}

-- Операції життєвого циклу Contest
pred startContest[c: Contest] {
  c.cStatus in Draft + Scheduled
  cStatus' = cStatus ++ c -> Running
  unchangedSubmissionsAndAppeals
}

pred freezeContest[c: Contest] {
  c.cStatus = Running
  cStatus' = cStatus ++ c -> Frozen
  unchangedSubmissionsAndAppeals
}

pred finishContest[c: Contest] {
  c.cStatus in acceptingContests
  cStatus' = cStatus ++ c -> Finished
  unchangedSubmissionsAndAppeals
}

-- Операції життєвого циклу Submission (переходи діаграми станів Лаб. №5 + Z Лаб. №7)
pred submitSolution[s: Submission, c: Contest] {
  no s.sStatus
  c.cStatus in acceptingContests
  s.codeSize <= c.maxSize
  sStatus' = sStatus + s -> Queued
  sContest' = sContest + s -> c
  cStatus' = cStatus
  savedSubstate' = savedSubstate
  appealOf' = appealOf
  aStatus' = aStatus
}

pred startEvaluation[s: Submission] {
  some s.sStatus and s.sStatus in Queued + Rejudging
  setSubStatus[s, Compiling]
  savedSubstate' = savedSubstate
  unchangedContestAndAppeals
}

pred compilationSucceeded[s: Submission] {
  s.sStatus = Compiling
  setSubStatus[s, RunningTests]
  savedSubstate' = savedSubstate
  unchangedContestAndAppeals
}

pred testExecuted[s: Submission] {
  s.sStatus = RunningTests
  setSubStatus[s, CheckingOutput]
  savedSubstate' = savedSubstate
  unchangedContestAndAppeals
}

pred checkPassedMoreTests[s: Submission] {
  s.sStatus = CheckingOutput
  setSubStatus[s, RunningTests]
  savedSubstate' = savedSubstate
  unchangedContestAndAppeals
}

pred applyVerdictAccepted[s: Submission] {
  s.sStatus = CheckingOutput
  setSubStatus[s, Accepted]
  savedSubstate' = savedSubstate
  unchangedContestAndAppeals
}

pred applyVerdictRejected[s: Submission] {
  some s.sStatus and s.sStatus in evaluating
  setSubStatus[s, Rejected]
  savedSubstate' = savedSubstate
  unchangedContestAndAppeals
}

pred suspendEvaluation[s: Submission] {
  some s.sStatus and s.sStatus in evaluating
  savedSubstate' = savedSubstate + s -> s.sStatus
  setSubStatus[s, Suspended]
  unchangedContestAndAppeals
}

pred resumeEvaluation[s: Submission] {
  s.sStatus = Suspended
  some s.savedSubstate
  setSubStatus[s, s.savedSubstate]
  savedSubstate' = savedSubstate - s -> s.savedSubstate
  unchangedContestAndAppeals
}

pred markForRejudge[s: Submission] {
  some s.sStatus and s.sStatus in finalVerdicts
  -- Умова захисту інваріанта I6 (об'єкт мутаційного експерименту):
  no a: Appeal | a.appealOf = s and a.aStatus = AppealOpen
  setSubStatus[s, Rejudging]
  savedSubstate' = savedSubstate
  unchangedContestAndAppeals
}

pred disqualifySubmission[s: Submission] {
  some s.sStatus and s.sStatus in Accepted + Rejected
  setSubStatus[s, Disqualified]
  savedSubstate' = savedSubstate
  unchangedContestAndAppeals
}

-- Операції над Appeal
pred createAppeal[a: Appeal, s: Submission] {
  no a.appealOf and no a.aStatus
  some s.sStatus and s.sStatus in appealableVerdicts
  no appealOf.s
  appealOf' = appealOf + a -> s
  aStatus' = aStatus + a -> AppealOpen
  cStatus' = cStatus
  sStatus' = sStatus
  sContest' = sContest
  savedSubstate' = savedSubstate
}

pred resolveAppeal[a: Appeal, res: AppealStatus] {
  a.aStatus = AppealOpen
  res in AppealApproved + AppealRejected
  aStatus' = aStatus ++ a -> res
  appealOf' = appealOf
  cStatus' = cStatus
  sStatus' = sStatus
  sContest' = sContest
  savedSubstate' = savedSubstate
}

-- Порожній крок (stutter)
pred stutter {
  cStatus' = cStatus
  unchangedSubmissionsAndAppeals
}

pred step {
  stutter
  or (some c: Contest | startContest[c] or freezeContest[c] or finishContest[c])
  or (some s: Submission, c: Contest | submitSolution[s, c])
  or (some s: Submission |
        startEvaluation[s] or compilationSucceeded[s] or testExecuted[s]
        or checkPassedMoreTests[s] or applyVerdictAccepted[s] or applyVerdictRejected[s]
        or suspendEvaluation[s] or resumeEvaluation[s]
        or markForRejudge[s] or disqualifySubmission[s])
  or (some a: Appeal, s: Submission | createAppeal[a, s])
  or (some a: Appeal, res: AppealStatus | resolveAppeal[a, res])
}
fact Transitions { always step }

-- В1. Безпека: усі операції зберігають інваріант JudgeSystem (автоматизований ОД Лаб. №7)
assert InvariantPreserved { always Invariant }
check InvariantPreserved for 3 but 8 Int, 10 steps expect 0

-- В2. Досяжність: усі 9 станів діаграми станів Submission (Лаб. №5) досяжні
run ReachAllSubmissionStates {
  all st: SubmissionStatus | eventually some s: Submission | s.sStatus = st
} for 3 but 8 Int, 14 steps expect 1

-- В3. Повний сценарій: від подачі через паузу/відновлення [H] до фінального Accepted
run FullEvaluatedAccepted {
  some s: Submission |
    eventually (s.sStatus = Suspended and eventually s.sStatus = Accepted)
} for 2 but 8 Int, 10 steps expect 1

-- В4. Живучість без припущень: кожен розв'язок у черзі зрештою отримує фінальний вердикт
assert SubmissionEventuallyJudged {
  all s: Submission | always (
    (some s.sStatus and s.sStatus in Queued + Rejudging) implies
      eventually (some s.sStatus and s.sStatus in finalVerdicts)
  )
}
check SubmissionEventuallyJudged for 2 but 8 Int, 10 steps expect 1  -- КОНТРПРИКЛАД (stutter)

-- В5. Живучість за припущень справедливості щодо воркерів і скінченності тестів
pred Fairness {
  -- С1: воркер бере кожен розв'язок із черги (Queued/Rejudging) на компіляцію
  all s: Submission | always (
    (some s.sStatus and s.sStatus in Queued + Rejudging) implies eventually s.sStatus = Compiling
  )
  -- С2: компіляція завершується за скінченний час
  all s: Submission | always (s.sStatus = Compiling implies eventually s.sStatus != Compiling)
  -- С3: виконання тесту завершується за скінченний час (ліміт CPU)
  all s: Submission | always (s.sStatus = RunningTests implies eventually s.sStatus != RunningTests)
  -- С4: перевірка виводу чекером завершується за скінченний час
  all s: Submission | always (s.sStatus = CheckingOutput implies eventually s.sStatus != CheckingOutput)
  -- С5: пісочниця зрештою відновлює призупинений розв'язок
  all s: Submission | always (s.sStatus = Suspended implies eventually s.sStatus != Suspended)
  -- С6: набір тестів скінченний (цикл RunningTests <-> CheckingOutput не триває нескінченно)
  all s: Submission | always (
    (always eventually s.sStatus = CheckingOutput) implies
      eventually (some s.sStatus and s.sStatus in finalVerdicts + Suspended)
  )
}
assert LivenessWithFairness {
  Fairness implies
    (all s: Submission | always (
      (some s.sStatus and s.sStatus in Queued + Rejudging) implies
        eventually (some s.sStatus and s.sStatus in finalVerdicts)
    ))
}
check LivenessWithFairness for 2 but 8 Int, 10 steps expect 1  -- КОНТРПРИКЛАД: нескінченний цикл Suspend/Resume

-- В6. Живучість після додавання бізнес-правила обмеження кількості призупинень пісочниці
pred BoundedSuspensions {
  all s: Submission | eventually always s.sStatus != Suspended
}
assert LivenessWithRule {
  (Fairness and BoundedSuspensions) implies
    (all s: Submission | always (
      (some s.sStatus and s.sStatus in Queued + Rejudging) implies
        eventually (some s.sStatus and s.sStatus in finalVerdicts)
    ))
}
check LivenessWithRule for 2 but 8 Int, 10 steps expect 0

-- Перевірка здійсненності передумов В6 (захист від порожньої істини)
run FairnessConsistent {
  Fairness and BoundedSuspensions and some s: Submission | eventually s.sStatus = Accepted
} for 2 but 8 Int, 10 steps expect 1
```

**Ключові технічні рішення Alloy 6:**
- **Розрядність `8 Int`:** константа `MAX_CODE_SIZE_KB = 64` із ЛР 7 не вміщується в `4 Int` (`-8..7`) і навіть у `7 Int` (`-64..63`, де `64` переповнюється в `-64` і робить `1 <= size <= 64` суперечливим). Використання `8 Int` (`-128..127`) гарантує коректну арифметику без переповнень.
- **Охорона `some s.sStatus` для `lone`-полів:** оскільки в Alloy вираз `none in S` завжди істинний, у всіх передумовах і темпоральних формулах для `lone`-поля `sStatus` явно вказано `some s.sStatus and s.sStatus in ...`, що унеможливлює хибні спрацьовування на ще не поданих розв'язках.
- **Повні умови рамки та порожній крок:** кожна з 15 операцій фіксує або нове значення, або рівність `x' = x` для всіх 6 змінних полів (`cStatus`, `sStatus`, `sContest`, `savedSubstate`, `appealOf`, `aStatus`). Предикат `stutter` дозволяє системі не виконувати зайвих дій на нескінченних трасах.

### 4.2. Відповідність операцій Alloy переходам діаграми станів (ЛР 5) та Z-операціям (ЛР 7)

| Операція Alloy (`lab08_dynamic.als`) | Перехід діаграми станів `Submission` (ЛР 5) | Операція Z (ЛР 7) |
|---|---|---|
| `submitSolution[s, c]` | `[*]` → `Queued` (`UC07`–`UC08`) | `SubmitSolution` |
| `startEvaluation[s]` | `Queued` → `Compiling`, `Rejudging` → `Compiling` | — *(внутрішній крок)* |
| `compilationSucceeded[s]` | `Compiling` → `RunningTests` | — |
| `testExecuted[s]` | `RunningTests` → `CheckingOutput` | — |
| `checkPassedMoreTests[s]` | `CheckingOutput` → `RunningTests` | — |
| `applyVerdictAccepted[s]` | `CheckingOutput` → `Accepted` | — |
| `applyVerdictRejected[s]` | `Compiling` / `RunningTests` / `CheckingOutput` → `Rejected` | — |
| `suspendEvaluation[s]` | `Evaluating` → `Suspended` | `SuspendEvaluation` |
| `resumeEvaluation[s]` | `Suspended` → `Evaluating[H]` | `ResumeEvaluation` |
| `markForRejudge[s]` | `Accepted` / `Rejected` / `Disqualified` → `Rejudging` | — *(додано захист I6)* |
| `disqualifySubmission[s]` | `Accepted` / `Rejected` → `Disqualified` | `DisqualifySubmission` |
| `createAppeal[a, s]`, `resolveAppeal[a, res]` | Взаємодія `Submission` з `Appeal` (`UC11`, `UC16`) | `CreateAppeal` (+ закриття апеляції) |
| `startContest[c]`, `freezeContest[c]`, `finishContest[c]` | Життєвий цикл зовнішньої сутності `Contest` | — *(вводить `Running`/`Frozen`/`Finished`)* |

*(Примітка: внутрішній перехід `reportResourceUsage(...)` із ЛР 5 не змінює жодного зі змодельованих полів стану, тому поглинається порожнім кроком `stutter`.)*

## 5. Перевірки безпеки, досяжності, живучості та мутаційний експеримент

### 5.1. Перевірки безпеки та досяжності (В1–В3)

- **В1 (`InvariantPreserved`, безпека):** перевіряє `always Invariant` (усі 8 умов зі схеми `JudgeSystem` ЛР 7) для всіх 15 операцій у межах `for 3 but 8 Int, 10 steps` — контрприкладу немає (`expect 0`). Це автоматизує й розширює ручні обов'язки доведення ОД1–ОД3 із ЛР 7 на повний набір переходів `Submission`, `Contest` і `Appeal`.
- **В2 (`ReachAllSubmissionStates`, досяжність):** перевіряє, що кожен із 9 станів `SubmissionStatus` досяжний за скінченну кількість кроків (`for 3 but 8 Int, 14 steps`, `expect 1`). Найкоротша знайдена траса досягає всіх 9 станів за **11 кроків**: `submitSolution` (`Queued`) → `startEvaluation` (`Compiling`) → `compilationSucceeded` (`RunningTests`) → `testExecuted` (`CheckingOutput`) → `applyVerdictAccepted` (`Accepted`) → `markForRejudge` (`Rejudging`) → `startEvaluation` (`Compiling`) → `suspendEvaluation` (`Suspended`) → `resumeEvaluation` (`Compiling`) → `applyVerdictRejected` (`Rejected`) → `disqualifySubmission` (`Disqualified`). «Мертвих» станів у моделі немає.
- **В3 (`FullEvaluatedAccepted`, здійсненність):** підтверджує повний сценарій від початкового стану через призупинення `Suspended` і відновлення через історію `[H]` до фінального `Accepted` (`expect 1`), що доводить відсутність порожньої істини у В1.

### 5.2. Аналіз живучості та припущення справедливості (В4–В6)

**В4 (`SubmissionEventuallyJudged` без припущень):** властивість «кожен розв'язок у черзі `Queued` або `Rejudging` зрештою отримає фінальний вердикт (`Accepted`, `Rejected` або `Disqualified`)» має тривіальний контрприклад (`expect 1`): після `submitSolution[Submission0, Contest0]` система нескінченно виконує `stutter`, оскільки жоден воркер не зобов'язаний забирати завдання з черги.

**Припущення справедливості щодо середовища (`Fairness` — С1–С6):**
- **С1 (активність черги):** воркер `JudgeOrchestrator` зрештою забирає кожен `Queued`/`Rejudging` сабміт на компіляцію (`Compiling`).
- **С2–С4 (скінченність етапів пісочниці):** компіляція, виконання тесту (обмежене `timeLimitMs`) і робота чекера завершуються за скінченний час.
- **С5 (відновлення інфраструктури):** після тимчасової недоступності пісочниці воркер зрештою стає доступним і викликає `resumeEvaluation`.
- **С6 (скінченність набору тестів):** оскільки кожна задача має скінченну кількість `TestCase`, цикл `RunningTests <-> CheckingOutput` не може тривати нескінченно. *(Важливо: зовнішній `always` у С6 гарантує, що скінченність діє й після одноразового відновлення з `Suspended`.)*

**В5 (`LivenessWithFairness` — нетривіальний контрприклад):** навіть за виконання всіх шести припущень С1–С6 аналізатор знаходить нескінченну трасу-«ласо» (`expect 1`):

Файл візуалізації: [lab08_ce_liveness.puml](lab08_ce_liveness.puml)

```plantuml
@startuml
title check LivenessWithFairness — траса-контрприклад (ласо)
skinparam defaultFontName "DejaVu Sans"
hide empty description
skinparam state {
  BackgroundColor #F5F9FF
  BorderColor #2F6DB5
}

state "Стан 0" as S0 : Contest0.cStatus = Running (maxSize = 64)
Submission0.sStatus = none (codeSize = 12)
savedSubstate = none
state "Стан 1" as S1 : Submission0.sStatus = Queued
Submission0.sContest = Contest0
state "Стан 2 (початок циклу)" as S2 #FFF4D6 : Submission0.sStatus = Compiling
savedSubstate = none
state "Стан 3" as S3 #FFF4D6 : Submission0.sStatus = Suspended
savedSubstate = Compiling

[*] --> S0
S0 --> S1 : submitSolution[Submission0, Contest0]
S1 --> S2 : startEvaluation[Submission0]
S2 --> S3 : suspendEvaluation[Submission0]
S3 -[#C0392B,bold]-> S2 : <color:#C0392B>**resumeEvaluation[Submission0]** — повтор без кінця</color>

note bottom of S3
  Усі припущення справедливості С1–С6 виконуються:
  воркер бере задачу, компіляція не зависає, пісочниця відновлюється,
  але Submission0 ніколи не досягає finalVerdicts (Accepted/Rejected/Disqualified).
end note
@enduml
```

На кроках 2–3 сабміт потрапляє в нескінченний цикл `Compiling → suspendEvaluation → Suspended → resumeEvaluation → Compiling → ...`. Кожне з припущень С1–С6 формально виконане (компіляція щоразу полишається, `Suspended` щоразу відновлюється), але розв'язок **ніколи** не доходить до фінального вердикту! Це безпосередньо підтверджує розбіжність, помічену ще в ЛР 6 (розд. 3.5): у моделі ЛР 5 немає верхньої межі на кількість пауз/ретраїв пісочниці.

**В6 (`LivenessWithRule` після додавання бізнес-правила `BoundedSuspensions`):** вводимо бізнес-правило обмеженої кількості призупинень (`eventually always s.sStatus != Suspended` — у реалізації ЛР 11 це лічильник `suspendCount <= MAX_SUSPENDS`, після вичерпання якого сабміт отримує системний статус або ескалюється адміністратору). Із `(Fairness and BoundedSuspensions)` властивість живучості В6 виконується без контрприкладів (`expect 0`), а команда `FairnessConsistent` (`expect 1`) підтверджує, що передумови В6 несуперечливі.

### 5.3. Мутаційний експеримент

Щоб перевірити, що успіх перевірки безпеки В1 не є випадковістю, проведено мутацію: в операції `markForRejudge[s]` закоментовано одну умову передумови — `no a: Appeal | a.appealOf = s and a.aStatus = AppealOpen` («на розв'язок немає відкритої апеляції»).

Повторний запуск перевірки безпеки `InvariantPreserved` знаходить **5-кроковий контрприклад**, що порушує інваріант **I6**:

| Крок | Операція | Стан системи після кроку |
|---|---|---|
| 0 | *(Початковий стан)* | `Contest0.cStatus = Running`, `Submission0.sStatus = none`, `Appeal0` не створено |
| 1 | `submitSolution[Submission0, Contest0]` | `Submission0.sStatus = Queued`, `Submission0.sContest = Contest0` |
| 2 | `startEvaluation[Submission0]` | `Submission0.sStatus = Compiling` |
| 3 | `applyVerdictRejected[Submission0]` | `Submission0.sStatus = Rejected` |
| 4 | `createAppeal[Appeal0, Submission0]` | `Appeal0.appealOf = Submission0`, `Appeal0.aStatus = AppealOpen` *(I6 виконується: `Rejected ∈ appealableVerdicts`)* |
| 5 | `markForRejudge[Submission0]` *(мутована)* | `Submission0.sStatus = Rejudging`, `Appeal0.aStatus = AppealOpen` — **порушено інваріант I6 (`Rejudging ∉ {Rejected, Disqualified}`)** |

Експеримент підтвердив, що перевірка безпеки в Alloy реально виявляє втрату навіть однієї передумови, яка захищає міжсутнісний інваріант між `Submission` та `Appeal`.

## 6. Звіт верифікації

### 6.1. Зведена таблиця перевірок (частини А і Б)

| № | Властивість | Вид | Команда | Межа | Результат | Висновок |
|---|---|---|---|---|---|---|
| 1 | Здійсненність подачі з тестами й апеляцією | Здійсненність | `run showContestSubmission` | 3 | Екземпляр знайдено (`expect 1`) | Факти статичної моделі несуперечливі |
| 2 | Здійсненність командної подачі | Здійсненність | `run showTeamContest` | 3 | Екземпляр знайдено (`expect 1`) | Зв'язки `Team`–`Contest`–`Submission` узгоджені |
| 3 | Неподільність `TestCase` між задачами | Структурна | `check NoSharedTestCase` | 5 | Контрприкладу немає (`expect 0`) | Композиція `Problem *-- TestCase` коректна |
| 4 | Унікальність конкурсанта в `ScoreboardEntry` | Структурна | `check UniqueCompetitorInScoreboard` | 5 (2) | **Контрприклад (`expect 1`)** | Виявлено дефект ЛР 2 — бракує OCL `isUnique` |
| 5 | Неподільність `ScoreboardEntry` між контестами | Структурна | `check NoSharedScoreboardEntry` | 5 | Контрприкладу немає (`expect 0`) | Композиція `Contest *-- ScoreboardEntry` коректна |
| 6 | Участь одного `Participant` у двох `Team` одного контесту | Валідація | `run ParticipantInTwoTeamsOfSameContest` | 3 | **Екземпляр знайдено (`expect 1`)** | Потрібне обмеження унікальності учасника в межах контесту |
| 7 | Збереження інваріанта `JudgeSystem` (I1–I8) | Безпека | `check InvariantPreserved` | 3, `8 Int`, 10 steps | Контрприкладу немає (`expect 0`) | Усі 15 операцій зберігають інваріант ЛР 7 |
| 8 | Досяжність усіх 9 станів `SubmissionStatus` | Досяжність | `run ReachAllSubmissionStates` | 3, `8 Int`, 14 steps | Екземпляр знайдено (11 кроків, `expect 1`) | «Мертвих» станів у ЛР 5 немає |
| 9 | Повний сценарій із `Suspended` → `[H]` → `Accepted` | Здійсненність | `run FullEvaluatedAccepted` | 2, `8 Int`, 10 steps | Екземпляр знайдено (`expect 1`) | Основна траса можлива; В1 — не порожня істина |
| 10 | Завершення перевірки без припущень | Живучість | `check SubmissionEventuallyJudged` | 2, `8 Int`, 10 steps | **Контрприклад (`expect 1`)** | Потрібні припущення справедливості щодо воркерів |
| 11 | Завершення перевірки за `Fairness` (С1–С6) | Живучість | `check LivenessWithFairness` | 2, `8 Int`, 10 steps | **Контрприклад (`expect 1`)** | Нескінченний цикл `Suspend`/`Resume` (ласо) |
| 12 | Завершення перевірки з `BoundedSuspensions` | Живучість | `check LivenessWithRule` | 2, `8 Int`, 10 steps | Контрприкладу немає (`expect 0`) | Живучість гарантується за обмеженої кількості пауз |
| 13 | Несуперечливість передумов В6 | Здійсненність | `run FairnessConsistent` | 2, `8 Int`, 10 steps | Екземпляр знайдено (`expect 1`) | В6 — не порожня істина |
| 14 | Мутація `markForRejudge` (без перевірки `AppealOpen`) | Безпека (мутація) | `check InvariantPreserved` *(мутована)* | 3, `8 Int`, 10 steps | **Контрприклад (5 кроків)** | Порушення I6 підтверджує чутливість перевірки В1 |

*(Примітка: коректність перехідної системи, досяжність усіх 9 станів, відсутність порушень I1–I8 на графі станів та 5-крокову мутаційну трасу додатково перевірено програмним перебором; для отримання інтерактивних візуалізацій файли `.als` готові до запуску командою `Execute All` в Alloy Analyzer 6.2.0.)*

### 6.2. Таблиця узгодженості моделей (ЛР 1–7) та план усунення розбіжностей

| № | Виявлена розбіжність | Де виявлено | Тип розбіжності | Пропозиція щодо усунення |
|---|---|---|---|---|
| **Р1** | Діаграма класів ЛР 2 дозволяє кілька `ScoreboardEntry` для одного `Competitor` в одному `Contest` | Статична модель, Т2 (`UniqueCompetitorInScoreboard`) | Дефект моделі (ЛР 2) | Додати OCL-інваріант `self.entries->isUnique(e \| e.competitor)` та унікальний ключ у БД (ЛР 11) |
| **Р2** | Один `Participant` може одночасно входити до двох різних `Team` в одному `Contest` | Статична модель, С1 (`ParticipantInTwoTeamsOfSameContest`) | Питання до замовника / дефект вимог (ЛР 1–2) | Додати бізнес-правило в `UC06` і обмеження в `Team.addMember()`: учасник входить щонайбільше в одну команду в межах одного контесту |
| **Р3** | Необмежений цикл `Evaluating → Suspended → Evaluating[H]` порушує живучість перевірки розв'язків | Динамічна модель, В5 (`LivenessWithFairness`); ЛР 5 і ЛР 6 А | Дефект вимог і моделі (ЛР 5–6) | Ввести лічильник `suspendCount` (`MAX_SUSPENDS`) і вихідний перехід `Suspended --> Queued` або ескалацію при перевищенні ліміту |
| **Р4** | Перехід `markForRejudge()` у ЛР 5 дозволяв перетестування `Rejected`-сабміту за наявності відкритої апеляції `AppealOpen`, порушуючи I6 із ЛР 7 | Динамічна модель (мутаційний експеримент) | Розбіжність між ЛР 5 і ЛР 7 | Уточнити передумову `markForRejudge()`: відкриті апеляції мають бути розглянуті до запуску `Rejudge` або автоматично закриватися під час `triggerRejudge()` |
| **Р5** | У Z-специфікації ЛР 7 не було окремих операцій переходу `Contest` (`Draft → Running → Frozen → Finished`) та закриття `Appeal` (`resolveAppeal`) | Побудова динамічної моделі (Частина Б) | Свідоме спрощення ЛР 7 | Додати операції `StartContest`, `FreezeContest`, `FinishContest` і `ResolveAppeal` при розширенні формальної моделі |
| **Р6** | У діаграмі діяльності ЛР 4 (`repeat`) не відображено гілку тимчасового призупинення `Suspended` (наявну в ЛР 5 і ЛР 6 А) | Порівняння динамічної моделі з ЛР 4 | Свідоме спрощення ЛР 4 | Зафіксувати, що ЛР 4 моделює функціональний бізнес-потік `UC07`, а відмовостійкість пісочниці (`Suspended`) — операційний рівень ЛР 5–6 і ЛР 8 |

## 7. Протокол використання ШІ

**Що запитувалося в ШІ:** перекласти фрагмент діаграми класів ЛР 2 і Z-схеми `JudgeSystem` ЛР 7 у чернетку моделей Alloy 6, запропонувати набір тверджень безпеки й живучості та перевірити синтаксис темпоральних операторів.

**Які дефекти виявлено в чернетці ШІ та як їх виправлено:**

| Дефект у чернетці ШІ | Категорія помилки | Як виправлено |
|---|---|---|
| Використав межу `7 Int` (`-64..63`) при константі `MAX_CODE_SIZE_KB = 64` | Переповнення цілого типу (`64` перетворюється на `-64` → порожня істина) | Збільшено розрядність до `8 Int` (`-128..127`) у всіх командах динамічної моделі |
| Написав у передумовах `s.sStatus in evaluating` без перевірки `some s.sStatus` | Семантична помилка Alloy (`none in S` є істинним для `lone`-полів) | Додано `some s.sStatus and ...` у кожну передумову й формулу, що перевіряє належність `lone`-поля множині |
| Записав властивість `UniqueCompetitorInScoreboard` як `fact`, а не `assert`, і пропустив зовнішній `always` у припущенні С6 | Приховування дефекту ЛР 2 та ослаблена LTL-формула С6 | Перенесено `UniqueCompetitorInScoreboard` в `assert` (знайдено контрприклад Т2), додано зовнішній `always` у С6 |
| У початковому варіанті `markForRejudge` не врахував інваріант I6 (`AppealOpen`), що порушувало `InvariantPreserved` | Конфлікт між операцією ЛР 5 та інваріантом ЛР 7 | Додано передумову `no a: Appeal \| a.appealOf = s and a.aStatus = AppealOpen` і використано саме цю умову в мутаційному експерименті |

## 8. Висновки

У межах Лабораторної роботи №8 створено статичну (`lab08_static.als`, 11 сигнатур, 7 фактів, 6 команд) та динамічну (`lab08_dynamic.als`, 6 `var`-полів, 15 операцій, 8 умов інваріанта, 8 команд) моделі критичного фрагмента `CodeArena` мовою Alloy 6. Верифікація підтвердила коректність композицій і збереження всіх 8 умов інваріанта `JudgeSystem` на всіх операціях, досяжність усіх 9 станів `SubmissionStatus` за 11 кроків та чутливість перевірки безпеки в 5-кроковому мутаційному експерименті.

Порівняно з ручною перевіркою в ЛР 6 і ЛР 7, формальний аналіз в Alloy виявив одразу чотири нетривіальні проблеми, які легко пропустити візуально: можливість дублювання рядків `ScoreboardEntry` для одного конкурсанта в контесті (Р1), можливість подвійного членства учасника в двох командах одного раунду (Р2 — питання валідації), конфлікт між запуском `Rejudge` і відкритою апеляцією `AppealOpen` (Р4) та нескінченну трасу-«ласо» `Suspend ↔ Resume`, яка порушує живучість перевірки без явного бізнес-правила `BoundedSuspensions` (Р3). Усі виявлені обмеження зафіксовано в `glossary.md` для подальшої архітектурної деталізації та кодогенерації (ЛР 9–11).
