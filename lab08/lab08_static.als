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
