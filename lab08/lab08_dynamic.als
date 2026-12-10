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
