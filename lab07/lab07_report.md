# Лабораторна робота №7. Формальна специфікація фрагмента системи (Z-нотація та VDM)

**Студент:** Грицай Іван Вікторович, ІПЗ-23-5 · **Предметна область:** Платформа для змагань з програмування (`CodeArena`, див. [lab01](../lab01/lab01_report.md))

## 1. Мета

Скласти формальну специфікацію критичного фрагмента платформи `CodeArena` у двох нотаціях — **Z-нотації** та мовою **VDM-SL**, виконати неформальні обов'язки доведення (початковий стан, збереження інваріанта, обчислення передумови), перевірити простежуваність до UML-моделей попередніх лабораторних робіт (ЛР 1–6) та зафіксувати виявлені неоднозначності вимог і розбіжності моделей.

## 2. Обґрунтування вибору фрагмента та бізнес-правила

Для формалізації обрано найкритичніший вузол `CodeArena` — **підсистему приймання, перевірки розв'язків та оскарження вердиктів (`JudgeSystem`)**, що охоплює три пов'язані доменні сутності з діаграми класів [lab02_classes.puml](../lab02/lab02_classes.puml): `Submission` (клас із повною діаграмою станів із [lab05_state.puml](../lab05/lab05_state.puml)), `Contest` та `Appeal`.

**Чому саме цей фрагмент є найкритичнішим:**
- тут перетинаються одразу кілька жорстких доменних обмежень: подача розв'язків лише у вікні активного контесту (`UC07`–`UC08`), числовий ліміт розміру вихідного коду, ексклюзивність апеляції на один сабміт (`1 -- 0..1`), збереження контрольної точки підстану `Evaluating[H]` при паузі пісочниці (`Suspended`) та заборона дискваліфікації розв'язку під час його активної перевірки (`UC18`–`UC19`, ЛР 6 Сценарій Б);
- порушення будь-якого з цих правил призводить до пошкодження турнірної таблиці, втрати контексту перевірки або гонки станів між воркером пісочниці та модератором.

### 2.1. Перелік бізнес-правил фрагмента

| № | Бізнес-правило природною мовою | Джерело в попередніх ЛР |
|---|---|---|
| **П1** | Кожен розв'язок належить не більше ніж одному контесту (для архівного дорішування контест відсутній) | Асоціація `Contest "0..1" -- "0..*" Submission` (ЛР 2), альт. `3б` `UC07` (ЛР 1) |
| **П2** | Кожна апеляція оскаржує рівно один розв'язок, і на один розв'язок може бути подано не більше ніж одну апеляцію | Асоціація `Submission "1" -- "0..1" Appeal` (ЛР 2), `UC11` (ЛР 1) |
| **П3** | Розмір коду будь-якого розв'язку та ліміт контесту лежать у межах платформи від `1` до `64` КБ; при подачі в контест розмір коду не перевищує ліміт цього контесту | `Contest.maxSubmissionSizeKb`, `Submission.validateConstraints()` (ЛР 2), `contest1` (ЛР 3), `UC08` (ЛР 1) |
| **П4** | Відправити новий розв'язок у межах контесту можна лише тоді, коли контест перебуває у стані `Running` або `Frozen`; контести в статусі `Draft` або `Scheduled` не можуть мати прив'язаних розв'язків | Передумова `UC07` (ЛР 1, ЛР 4), `ContestStatus` (ЛР 2) |
| **П5** | Розв'язок має збережену контрольну точку підстану `Evaluating` (`Compiling`, `RunningTests` або `CheckingOutput`) тоді й лише тоді, коли його поточний статус — `Suspended`; відновлення повертає сабміт саме в цей підстан | Складений стан `Evaluating`, `Suspended` і псевдостан історії `Evaluating[H]` (ЛР 5), Сценарій А (ЛР 6) |
| **П6** | Відкрита апеляція (`AppealOpen`) може існувати лише для розв'язку з несприятливим фінальним вердиктом (`Rejected` або `Disqualified`) | `UC11` (ЛР 1), стани `Submission` (ЛР 5) |
| **П7** | Дискваліфікувати розв'язок можна лише зі стану `Accepted` або `Rejected`; для незавершеного (`Queued`, `Evaluating`, `Suspended`, `Rejudging`) чи вже дискваліфікованого розв'язку операція відхиляється без зміни стану | Навмисно відсутні переходи `disqualify()` (ЛР 5), `alt` у Сценарії Б (ЛР 6) |
| **П8** | Перелік зарахованих розв'язків контесту містить лише розв'язки цього контесту зі статусом `Accepted` | Передумова `UC18` (ЛР 1), `ScoreboardEntry.recalculate()` (ЛР 2) |

### 2.2. Неоднозначності вимог, виявлені під час формалізації

| № | Що було неоднозначним у попередніх ЛР | Чому проблема стала видимою при формалізації | Прийняте рішення |
|---|---|---|---|
| **Н1** | Чи є обмеження `size ≤ Contest.maxSubmissionSizeKb` інваріантом стану чи передумовою подачі? | Якби умову `subCodeSize s ≤ contestMaxSize c` записати в інваріант, то зменшення `maxSubmissionSizeKb` організатором під час контесту зробило б усі раніше подані розв'язки невалідними | Платформна стеля `1 .. MAX_CODE_SIZE_KB` (`64` КБ) закріплена в типі (інваріант), а перевірка індивідуального ліміту контесту `size? ≤ contestMaxSize c?` винесена в **передумову** `SubmitSolution` |
| **Н2** | На які саме стани `Submission` дозволено подавати апеляцію (`UC11`) і що відбувається з апеляцією під час `Rejudging`? | У ЛР 1 зазначено «за незгоди з вердиктом або дискваліфікацією», що не обмежувало подачу апеляції на `Accepted` і могло б конфліктувати з переходом у `Rejudging` після задоволення апеляції | В інваріанті обмежено саме **відкриті** апеляції: `appealStatus a = AppealOpen ⇒ subStatus (appealOf a) ∈ {Rejected, Disqualified}`. Після схвалення (`AppealApproved`) або відхилення (`AppealRejected`) апеляція перестає бути відкритою і не блокує `Rejudging` |
| **Н3** | Де зберігається активний підстан для псевдостану неглибокої історії `Evaluating[H]` (ЛР 5) і як уникнути колізії конструктора `Rejected` між `SubmissionStatus` і `AppealStatus`? | У діаграмі станів `[H]` — візуальний маркер без змінної стану, а в Z конструктори різних вільних типів не можуть мати однакові імена | Введено явну змінну стану `savedSubstate : SUBMISSION ⇸ evaluating` (інваріант I8); для `APPEAL_STATUS` використано однозначні імена `AppealOpen`, `AppealApproved`, `AppealRejected` (усі ідентифікатори — латиницею за `glossary.md`, що також усуває конфлікт українського апострофа зі штрихом `'` у Z) |

## 3. Z-специфікація

Повний текст специфікації винесено в окремий файл: [lab07_spec_z.txt](lab07_spec_z.txt).

### 3.1. Базові типи, вільні типи та константи

```text
[SUBMISSION, CONTEST, APPEAL]

SUBMISSION_STATUS ::= Queued | Compiling | RunningTests | CheckingOutput
                    | Suspended | Accepted | Rejected | Rejudging | Disqualified

CONTEST_STATUS ::= Draft | Scheduled | Running | Frozen | Finished

APPEAL_STATUS ::= AppealOpen | AppealApproved | AppealRejected

evaluating == {Compiling, RunningTests, CheckingOutput}
acceptingContests == {Running, Frozen}
startedContests == {Running, Frozen, Finished}
appealableVerdicts == {Rejected, Disqualified}

│ MAX_CODE_SIZE_KB : ℕ
├──────────────────────────
│ MAX_CODE_SIZE_KB = 64
```

*Пояснення:* використано 3 базові типи (`SUBMISSION`, `CONTEST`, `APPEAL`) та 3 вільні типи, де `SUBMISSION_STATUS` містить усі 9 станів із [lab05_state.puml](../lab05/lab05_state.puml), а абревіатура `evaluating` розгортає складений стан `Evaluating`. Аксіоматична константа `MAX_CODE_SIZE_KB = 64` узгоджена з `contest1.maxSubmissionSizeKb = 64` із ЛР 3.

### 3.2. Схема стану `JudgeSystem` та правила, виражені структурою

```text
┌─ JudgeSystem ──────────────────────────────────────────────────────────
│ contestStatus  : CONTEST ⇸ CONTEST_STATUS
│ contestMaxSize : CONTEST ⇸ 1 .. MAX_CODE_SIZE_KB
│ subStatus      : SUBMISSION ⇸ SUBMISSION_STATUS
│ subContest     : SUBMISSION ⇸ CONTEST
│ subCodeSize    : SUBMISSION ⇸ 1 .. MAX_CODE_SIZE_KB
│ appealOf       : APPEAL ⤔ SUBMISSION
│ appealStatus   : APPEAL ⇸ APPEAL_STATUS
│ savedSubstate  : SUBMISSION ⇸ evaluating
├────────────────────────────────────────────────────────────────────────
│ dom contestMaxSize = dom contestStatus
│ dom subCodeSize = dom subStatus
│ dom subContest ⊆ dom subStatus
│ ran subContest ⊆ { c : dom contestStatus | contestStatus c ∈ startedContests }
│ dom appealStatus = dom appealOf
│ ran appealOf ⊆ dom subStatus
│ ∀ a : dom appealOf • appealStatus a = AppealOpen ⇒ subStatus (appealOf a) ∈ appealableVerdicts
│ dom savedSubstate = { s : dom subStatus | subStatus s = Suspended }
└────────────────────────────────────────────────────────────────────────
```

**Правила, виражені структурою (без окремих предикатів в інваріанті):**
- **П1:** часткова функція `subContest : SUBMISSION ⇸ CONTEST` структурно гарантує, що один розв'язок належить не більше ніж одному контесту, і водночас допускає архівні розв'язки поза `dom subContest`.
- **П2:** часткова **ін'єкція** `appealOf : APPEAL ⤔ SUBMISSION` структурно гарантує одразу два напрямки множинності `1 -- 0..1` з ЛР 2: кожна апеляція вказує не більше ніж на один розв'язок (функціональність), а кожен розв'язок може мати не більше однієї апеляції (ін'єктивність).
- **П3 (платформна межа):** інтервальний тип `1 .. MAX_CODE_SIZE_KB` для `contestMaxSize` і `subCodeSize` структурно забороняє нульові, від'ємні або надмірні значення розміру коду.
- **П5 (область значень контрольної точки):** тип `savedSubstate : SUBMISSION ⇸ evaluating` структурно гарантує, що зберегти для історії `[H]` можна лише один із трьох підстанів `Evaluating`.

**Міжсутнісні інваріанти (нижня частина схеми):**
- рядок 4 (`ran subContest ⊆ ...`) пов'язує `SUBMISSION` та `CONTEST`, забороняючи розв'язки у контестах `Draft`/`Scheduled` (П4);
- рядки 6 і 7 (`ran appealOf ⊆ dom subStatus` та квантор `∀ a : dom appealOf • ...`) пов'язують `APPEAL` та `SUBMISSION`, дозволяючи відкриті апеляції лише на `Rejected` або `Disqualified` (П6);
- рядок 8 (`dom savedSubstate = ...`) жорстко синхронізує наявність контрольної точки історії зі станом `Suspended` (П5).

### 3.3. Початковий стан

```text
┌─ InitJudgeSystem ──────────────────────────────────────────────────────
│ JudgeSystem'
├────────────────────────────────────────────────────────────────────────
│ contestStatus' = ∅ ∧ contestMaxSize' = ∅
│ subStatus' = ∅ ∧ subContest' = ∅ ∧ subCodeSize' = ∅
│ appealOf' = ∅ ∧ appealStatus' = ∅ ∧ savedSubstate' = ∅
└────────────────────────────────────────────────────────────────────────
```

### 3.4. Операції зміни стану (`Δ`) та запит (`Ξ`)

**Операція 1: `SubmitSolution`** — приймання нового розв'язку (`[*] --> Queued` у ЛР 5, `UC07`–`UC08` у ЛР 4 і Сценарій А у ЛР 6).

```text
┌─ SubmitSolution ───────────────────────────────────────────────────────
│ ΔJudgeSystem
│ s? : SUBMISSION
│ c? : CONTEST
│ size? : ℕ
├────────────────────────────────────────────────────────────────────────
│ s? ∉ dom subStatus
│ c? ∈ dom contestStatus
│ contestStatus c? ∈ acceptingContests
│ 1 ≤ size? ∧ size? ≤ contestMaxSize c?
│ subStatus' = subStatus ∪ {s? ↦ Queued}
│ subContest' = subContest ∪ {s? ↦ c?}
│ subCodeSize' = subCodeSize ∪ {s? ↦ size?}
│ contestStatus' = contestStatus ∧ contestMaxSize' = contestMaxSize
│ appealOf' = appealOf ∧ appealStatus' = appealStatus
│ savedSubstate' = savedSubstate
└────────────────────────────────────────────────────────────────────────
```

**Операція 2: `SuspendEvaluation`** — призупинення перевірки при недоступності пісочниці зі збереженням контрольної точки (`Evaluating --> Suspended` у ЛР 5, `opt sandboxUnavailable` у Сценарії А ЛР 6).

```text
┌─ SuspendEvaluation ────────────────────────────────────────────────────
│ ΔJudgeSystem
│ s? : SUBMISSION
│ saved! : SUBMISSION_STATUS
├────────────────────────────────────────────────────────────────────────
│ s? ∈ dom subStatus
│ subStatus s? ∈ evaluating
│ saved! = subStatus s?
│ savedSubstate' = savedSubstate ∪ {s? ↦ subStatus s?}
│ subStatus' = subStatus ⊕ {s? ↦ Suspended}
│ contestStatus' = contestStatus ∧ contestMaxSize' = contestMaxSize
│ subContest' = subContest ∧ subCodeSize' = subCodeSize
│ appealOf' = appealOf ∧ appealStatus' = appealStatus
└────────────────────────────────────────────────────────────────────────
```

**Операція 3: `ResumeEvaluation`** — відновлення перевірки через псевдостан неглибокої історії (`Suspended --> Evaluating[H]` у ЛР 5, Сценарій А ЛР 6).

```text
┌─ ResumeEvaluation ─────────────────────────────────────────────────────
│ ΔJudgeSystem
│ s? : SUBMISSION
│ restored! : SUBMISSION_STATUS
├────────────────────────────────────────────────────────────────────────
│ s? ∈ dom savedSubstate
│ restored! = savedSubstate s?
│ subStatus' = subStatus ⊕ {s? ↦ restored!}
│ savedSubstate' = {s?} ⩤ savedSubstate
│ contestStatus' = contestStatus ∧ contestMaxSize' = contestMaxSize
│ subContest' = subContest ∧ subCodeSize' = subCodeSize
│ appealOf' = appealOf ∧ appealStatus' = appealStatus
└────────────────────────────────────────────────────────────────────────
```

**Операція 4: `CreateAppeal`** — подача апеляції учасником на несприятливий вердикт (`UC11` ЛР 1, правило П2 і П6).

```text
┌─ CreateAppeal ─────────────────────────────────────────────────────────
│ ΔJudgeSystem
│ a? : APPEAL
│ s? : SUBMISSION
├────────────────────────────────────────────────────────────────────────
│ a? ∉ dom appealOf
│ s? ∈ dom subStatus
│ subStatus s? ∈ appealableVerdicts
│ s? ∉ ran appealOf
│ appealOf' = appealOf ∪ {a? ↦ s?}
│ appealStatus' = appealStatus ∪ {a? ↦ AppealOpen}
│ contestStatus' = contestStatus ∧ contestMaxSize' = contestMaxSize
│ subStatus' = subStatus ∧ subContest' = subContest
│ subCodeSize' = subCodeSize ∧ savedSubstate' = savedSubstate
└────────────────────────────────────────────────────────────────────────
```

**Операція 5 (`Ξ`-запит): `ContestAcceptedSubmissions`** — відбір прийнятих розв'язків контесту для скорингу й антиплагіату (`UC18`, правило П8).

```text
┌─ ContestAcceptedSubmissions ───────────────────────────────────────────
│ ΞJudgeSystem
│ c? : CONTEST
│ accepted! : ℙ SUBMISSION
├────────────────────────────────────────────────────────────────────────
│ c? ∈ dom contestStatus
│ accepted! = { s : dom subContest | subContest s = c? ∧ subStatus s = Accepted }
└────────────────────────────────────────────────────────────────────────
```

### 3.5. Повна операція: `DisqualifySubmissionTotal` (обчислення схем)

Реалізує правило П7 та розгалуження `alt` Сценарію Б (ЛР 6) із трьома помилковими ситуаціями, які разом із щасливим шляхом покривають усі можливі значення `s? : SUBMISSION`:

```text
RESPONSE ::= Ok | AlreadyDisqualified | EvaluationInProgress | UnknownSubmission

┌─ DisqualifySubmission ─────────────────────────────────────────────────
│ ΔJudgeSystem
│ s? : SUBMISSION
├────────────────────────────────────────────────────────────────────────
│ s? ∈ dom subStatus
│ subStatus s? ∈ {Accepted, Rejected}
│ subStatus' = subStatus ⊕ {s? ↦ Disqualified}
│ contestStatus' = contestStatus ∧ contestMaxSize' = contestMaxSize
│ subContest' = subContest ∧ subCodeSize' = subCodeSize
│ appealOf' = appealOf ∧ appealStatus' = appealStatus
│ savedSubstate' = savedSubstate
└────────────────────────────────────────────────────────────────────────

┌─ AlreadyDisqualifiedErr ───────────────────────────────────────────────
│ ΞJudgeSystem
│ s? : SUBMISSION
│ r! : RESPONSE
├────────────────────────────────────────────────────────────────────────
│ s? ∈ dom subStatus
│ subStatus s? = Disqualified
│ r! = AlreadyDisqualified
└────────────────────────────────────────────────────────────────────────

┌─ EvaluationInProgressErr ──────────────────────────────────────────────
│ ΞJudgeSystem
│ s? : SUBMISSION
│ r! : RESPONSE
├────────────────────────────────────────────────────────────────────────
│ s? ∈ dom subStatus
│ subStatus s? ∈ {Queued, Rejudging, Suspended} ∪ evaluating
│ r! = EvaluationInProgress
└────────────────────────────────────────────────────────────────────────

┌─ UnknownSubmissionErr ─────────────────────────────────────────────────
│ ΞJudgeSystem
│ s? : SUBMISSION
│ r! : RESPONSE
├────────────────────────────────────────────────────────────────────────
│ s? ∉ dom subStatus
│ r! = UnknownSubmission
└────────────────────────────────────────────────────────────────────────

Success ≙ [ r! : RESPONSE | r! = Ok ]

DisqualifySubmissionTotal ≙
  (DisqualifySubmission ∧ Success)
  ∨ AlreadyDisqualifiedErr
  ∨ EvaluationInProgressErr
  ∨ UnknownSubmissionErr
```

*Пояснення:* чотири складники (`{Accepted, Rejected}`, `{Disqualified}`, `{Queued, Rejudging, Suspended} ∪ evaluating` та `s? ∉ dom subStatus`) попарно не перетинаються і покривають всю множину можливих входів. У кожному помилковому випадку `ΞJudgeSystem` гарантує незмінність усіх 8 змінних стану.

## 4. VDM-SL специфікація

Повний текст специфікації винесено в окремий файл: [lab07_spec.vdmsl](lab07_spec.vdmsl).

```vdm
-- Лабораторна робота №7. Специфікація VDM-SL фрагмента платформи CodeArena:
-- перевірка розв'язків, призупинення з історією (Evaluating[H]) та апеляції.

values
  MAX_CODE_SIZE_KB : nat = 64

types
  IdSubmission = token;
  IdContest    = token;
  IdAppeal     = token;

  SubmissionStatus = <Queued> | <Compiling> | <RunningTests> | <CheckingOutput>
                   | <Suspended> | <Accepted> | <Rejected> | <Rejudging> | <Disqualified>;

  ContestStatus = <Draft> | <Scheduled> | <Running> | <Frozen> | <Finished>;

  AppealStatus = <AppealOpen> | <AppealApproved> | <AppealRejected>;

  EvaluatingSubstate = <Compiling> | <RunningTests> | <CheckingOutput>;

  CodeSizeKb = nat
  inv sz == 1 <= sz and sz <= MAX_CODE_SIZE_KB

values
  EVALUATING : set of SubmissionStatus = {<Compiling>, <RunningTests>, <CheckingOutput>};
  ACCEPTING_CONTESTS : set of ContestStatus = {<Running>, <Frozen>};
  STARTED_CONTESTS : set of ContestStatus = {<Running>, <Frozen>, <Finished>};
  APPEALABLE_VERDICTS : set of SubmissionStatus = {<Rejected>, <Disqualified>}

state JudgeSystem of
  contestStatus  : map IdContest to ContestStatus
  contestMaxSize : map IdContest to CodeSizeKb
  subStatus      : map IdSubmission to SubmissionStatus
  subContest     : map IdSubmission to IdContest
  subCodeSize    : map IdSubmission to CodeSizeKb
  appealOf       : inmap IdAppeal to IdSubmission
  appealStatus   : map IdAppeal to AppealStatus
  savedSubstate  : map IdSubmission to EvaluatingSubstate
inv mk_JudgeSystem(cs, cm, ss, sc, sz, ao, ast, sv) ==
  dom cm = dom cs
  and dom sz = dom ss
  and dom sc subset dom ss
  and rng sc subset {c | c in set dom cs & cs(c) in set STARTED_CONTESTS}
  and dom ast = dom ao
  and rng ao subset dom ss
  and (forall a in set dom ao & (ast(a) = <AppealOpen> => ss(ao(a)) in set APPEALABLE_VERDICTS))
  and dom sv = {s | s in set dom ss & ss(s) = <Suspended>}
init s == s = mk_JudgeSystem({|->}, {|->}, {|->}, {|->}, {|->}, {|->}, {|->}, {|->})
end

functions
  -- явна функція: множина прийнятих розв'язків контесту (відповідає Z-запиту ContestAcceptedSubmissions)
  acceptedInContest : IdContest * map IdSubmission to IdContest * map IdSubmission to SubmissionStatus -> set of IdSubmission
  acceptedInContest(c, sc, ss) ==
    {s | s in set dom sc & sc(s) = c and ss(s) = <Accepted>}
  pre dom sc subset dom ss;

  -- неявна функція: вибір зарахованого розв'язку найбільшого обсягу для пріоритетного AST-аналізу плагіату (UC18)
  largestSubmission(subs : set of IdSubmission, sizes : map IdSubmission to CodeSizeKb) s : IdSubmission
  pre subs <> {} and subs subset dom sizes
  post s in set subs and forall x in set subs & sizes(x) <= sizes(s)

operations
  SubmitSolution : IdSubmission * IdContest * CodeSizeKb ==> ()
  SubmitSolution(s, c, size) ==
    atomic (subStatus := subStatus munion {s |-> <Queued>};
            subContest := subContest munion {s |-> c};
            subCodeSize := subCodeSize munion {s |-> size})
  pre s not in set dom subStatus
      and c in set dom contestStatus
      and contestStatus(c) in set ACCEPTING_CONTESTS
      and size <= contestMaxSize(c)
  post subStatus = subStatus~ munion {s |-> <Queued>}
       and subContest = subContest~ munion {s |-> c}
       and subCodeSize = subCodeSize~ munion {s |-> size};

  SuspendEvaluation : IdSubmission ==> EvaluatingSubstate
  SuspendEvaluation(s) ==
    let prev = subStatus(s) in
     (atomic (savedSubstate := savedSubstate munion {s |-> prev};
              subStatus := subStatus ++ {s |-> <Suspended>});
      return prev)
  pre s in set dom subStatus and subStatus(s) in set EVALUATING
  post RESULT = subStatus~(s)
       and savedSubstate = savedSubstate~ munion {s |-> RESULT}
       and subStatus = subStatus~ ++ {s |-> <Suspended>};

  ResumeEvaluation : IdSubmission ==> EvaluatingSubstate
  ResumeEvaluation(s) ==
    let prev = savedSubstate(s) in
     (atomic (subStatus := subStatus ++ {s |-> prev};
              savedSubstate := {s} <-: savedSubstate);
      return prev)
  pre s in set dom savedSubstate
  post RESULT = savedSubstate~(s)
       and subStatus = subStatus~ ++ {s |-> RESULT}
       and savedSubstate = {s} <-: savedSubstate~
```

**Ключові особливості VDM-SL версії:**
- **Інваріант типу (`CodeSizeKb`):** числове обмеження `1 <= sz and sz <= MAX_CODE_SIZE_KB` винесене на рівень типу й автоматично діє як для `contestMaxSize`, так і для `subCodeSize` і параметра `SubmitSolution`.
- **Ін'єктивність через `inmap`:** `appealOf : inmap IdAppeal to IdSubmission` є прямим аналогом Z-ін'єкції `⤔`.
- **Конструкція `atomic (...)` в операціях:** усі три операції змінюють по 2–3 пов'язані змінні стану одночасно (наприклад, у `SuspendEvaluation` змінюються `savedSubstate` і `subStatus`). Обгортання в `atomic` забезпечує, що інваріант I8 (`dom sv = {s | ... & ss(s) = <Suspended>}`) перевіряється після завершення обох присвоєнь, а не в проміжному неузгодженому стані.
- **Явна і неявна функції:** явна `acceptedInContest` дослівно відтворює `Ξ`-запит `ContestAcceptedSubmissions`; неявна `largestSubmission` задає *що* потрібно обрати (зарахований розв'язок із максимальним обсягом коду для пріоритетного AST-аналізу в `UC18`), не фіксуючи алгоритм перебору й допускаючи будь-який із кількох розв'язків однакового максимального розміру.
- **Перевірка типів:** синтаксис VDM-SL перевірено вручну за стандартом ISO VDM-SL / Overture (відповідність доменів відображень, типізація `EvaluatingSubstate` як підтипу `SubmissionStatus`, коректність `~` у `post` та `RESULT`); локальна інсталяція Overture не використовувалась.

## 5. Обов'язки доведення (неформально, але строго)

### ОД1. Початковий стан `InitJudgeSystem` задовольняє інваріант `JudgeSystem`
У схемі `InitJudgeSystem` усі 8 змінних стану дорівнюють порожній множині `∅`. Тоді:
- I1: `dom contestMaxSize' = ∅ = dom contestStatus'`;
- I2: `dom subCodeSize' = ∅ = dom subStatus'`;
- I3: `dom subContest' = ∅ ⊆ ∅ = dom subStatus'`;
- I4: `ran subContest' = ∅ ⊆ ∅`;
- I5: `dom appealStatus' = ∅ = dom appealOf'`;
- I6: `ran appealOf' = ∅ ⊆ ∅ = dom subStatus'`;
- I7: універсальний квантор `∀ a : ∅ • ...` істинний тривіально;
- I8: `dom savedSubstate' = ∅ = { s : ∅ | ... }`.
Усі 8 рядків інваріанта виконуються — система має коректний стартовий стан.

### ОД2. Операція `SubmitSolution` зберігає інваріант `JudgeSystem`
Припустимо, інваріант виконується до операції та виконано всі передумови `SubmitSolution`. Змінюються лише `subStatus`, `subContest`, `subCodeSize` додаванням одного елемента `s?`:
- **Коректність типів нових відображень:** оскільки `s? ∉ dom subStatus`, то за I2 `s? ∉ dom subCodeSize` і за I3 `s? ∉ dom subContest`, тому об'єднання `{s? ↦ ...}` зберігає функціональність усіх трьох відображень. За передумовою `1 ≤ size? ≤ contestMaxSize c?` та типом `contestMaxSize` маємо `size? ∈ 1 .. MAX_CODE_SIZE_KB`.
- **I1:** `contestStatus`, `contestMaxSize` не змінюються.
- **I2:** `dom subCodeSize' = dom subCodeSize ∪ {s?} = dom subStatus ∪ {s?} = dom subStatus'`.
- **I3:** `dom subContest' = dom subContest ∪ {s?} ⊆ dom subStatus ∪ {s?} = dom subStatus'`.
- **I4:** `ran subContest' = ran subContest ∪ {c?}`. За передумовою `c? ∈ dom contestStatus` і `contestStatus c? ∈ acceptingContests = {Running, Frozen} ⊆ startedContests`, отже `c?` належить допустимій множині контестів.
- **I5–I6:** `appealOf`, `appealStatus` не змінюються; `ran appealOf ⊆ dom subStatus ⊆ dom subStatus'`.
- **I7:** за I6 `ran appealOf ⊆ dom subStatus`, а `s? ∉ dom subStatus`, отже жодна апеляція `a ∈ dom appealOf` не посилається на `s?`, і `subStatus' (appealOf a) = subStatus (appealOf a)`. Імплікація зберігається.
- **I8:** новий елемент має `subStatus' s? = Queued ≠ Suspended`, а `savedSubstate` не змінилася, тому рівність множин зберігається.
Інваріант повністю збережено.

### ОД3. Операції `SuspendEvaluation` та `ResumeEvaluation` зберігають інваріант `JudgeSystem`
**Для `SuspendEvaluation`:**
- **Функціональність `savedSubstate'`:** за передумовою `subStatus s? ∈ evaluating`, тому `subStatus s? ≠ Suspended`. За I8 до операції це означає `s? ∉ dom savedSubstate`, отже додавання `{s? ↦ subStatus s?}` утворює коректну часткову функцію `SUBMISSION ⇸ evaluating`.
- **I1–I6:** `dom subStatus' = dom subStatus` (оскільки `s? ∈ dom subStatus`), усі інші змінні з I1–I6 незмінні.
- **I7:** припустимо від супротивного, що існує `a ∈ dom appealOf` з `appealOf a = s?` і `appealStatus a = AppealOpen`. Тоді за I7 до операції `subStatus s? ∈ {Rejected, Disqualified}`, що суперечить передумові `subStatus s? ∈ evaluating` (множини не перетинаються). Отже, відкритих апеляцій на `s?` немає, і перехід у `Suspended` зберігає I7.
- **I8:** `s?` переходить у стан `Suspended` і одночасно додається до `dom savedSubstate' = dom savedSubstate ∪ {s?}` — рівність зберігається.

**Для `ResumeEvaluation`:**
- За передумовою `s? ∈ dom savedSubstate`, звідки за I8 до операції маємо `s? ∈ dom subStatus` і `subStatus s? = Suspended`, а за типом `savedSubstate` відновлене значення `restored! = savedSubstate s? ∈ evaluating` (`restored! ≠ Suspended`).
- **I1–I6:** `dom subStatus' = dom subStatus`, інші змінні незмінні.
- **I7:** до операції `subStatus s? = Suspended ∉ appealableVerdicts`, тож відкритих апеляцій на `s?` не існувало; зміна статусу на `restored! ∈ evaluating` зберігає I7.
- **I8:** `s?` виходить зі стану `Suspended` і одночасно вилучається з `dom savedSubstate' = dom savedSubstate \ {s?}` — рівність зберігається.

### ОД4. Обчислення передумови операції `SubmitSolution`

Перевіримо необхідність кожної умови в передумові `SubmitSolution`:

| Умова передумови | Категорія умови | Що станеться, якщо прибрати цю умову |
|---|---|---|
| `s? ∉ dom subStatus` | **Захист інваріанта та типів** | `subStatus ∪ {s? ↦ Queued}` перестав би бути функцією (якщо `subStatus s? ≠ Queued`), а існуючий сабміт (наприклад, `Accepted` або з відкритою апеляцією) було б перезаписано — порушення I7 та I8 |
| `c? ∈ dom contestStatus` | **Захист інваріанта та коректності виразів** | Вирази `contestStatus c?` і `contestMaxSize c?` стали б невизначеними, а додавання `c?` у `ran subContest'` порушило б інваріант I4 |
| `contestStatus c? ∈ acceptingContests` | **Захист I4 (`Draft`/`Scheduled`) + бізнес-політика (`Finished`)** | Для `Draft`/`Scheduled` порушився б інваріант I4; для `Finished` інваріант I4 формально б зберігся, але було б порушено бізнес-правило П4 (заборона здачі після завершення раунду) |
| `1 ≤ size? ∧ size? ≤ contestMaxSize c?` | **Захист типу (`1..64`) + бізнес-політика (`≤ contestMaxSize c?`)** | При `size? = 0` або `size? > 64` порушився б тип `subCodeSize`; при `contestMaxSize c? < size? ≤ 64` інваріант стану б зберігся, але було б порушено бізнес-правило П3 (`UC08`) |

Отже, жодна з чотирьох умов не є надлишковою: частина захищає структурну цілісність стану, а частина кодує бізнес-політику, яку не можна переносити в інваріант (див. Н1).

## 6. Простежуваність та відповідність UML-моделям

### 6.1. Таблиця простежуваності бізнес-правил

| Правило | Z-специфікація (`lab07_spec_z.txt`) | VDM-SL (`lab07_spec.vdmsl`) | Елемент UML-моделі (ЛР 1–6) |
|---|---|---|---|
| **П1** | Тип `subContest : SUBMISSION ⇸ CONTEST` (функція) + інваріант I3 | `subContest : map IdSubmission to IdContest`, `dom sc subset dom ss` | `Contest "0..1" -- "0..*" Submission` (ЛР 2) |
| **П2** | Тип `appealOf : APPEAL ⤔ SUBMISSION` (ін'єкція) + I6 | `appealOf : inmap IdAppeal to IdSubmission`, `rng ao subset dom ss` | `Submission "1" -- "0..1" Appeal` (ЛР 2), `UC11` (ЛР 1) |
| **П3** | Константа `MAX_CODE_SIZE_KB = 64`, тип `1 .. MAX_CODE_SIZE_KB`, передумова `SubmitSolution` | `MAX_CODE_SIZE_KB = 64`, тип `CodeSizeKb` з `inv`, `pre` у `SubmitSolution` | `Contest.maxSubmissionSizeKb`, `Submission.validateConstraints()` (ЛР 2), `UC08` (ЛР 1, 4) |
| **П4** | Інваріант I4 (`startedContests`) + передумова `SubmitSolution` (`acceptingContests`) | `inv` стану (`STARTED_CONTESTS`) + `pre` у `SubmitSolution` (`ACCEPTING_CONTESTS`) | Передумова `UC07` (ЛР 1, 4), `ContestStatus` (ЛР 2) |
| **П5** | Змінна `savedSubstate`, інваріант I8, `SuspendEvaluation`, `ResumeEvaluation` | `savedSubstate`, `inv` стану, `SuspendEvaluation`, `ResumeEvaluation` (`atomic`) | `Evaluating`, `Suspended`, `Evaluating[H]` (ЛР 5), `opt sandboxUnavailable` (ЛР 6 А) |
| **П6** | Інваріант I7 (`AppealOpen ⇒ appealableVerdicts`), `CreateAppeal` | `inv` стану (`<AppealOpen> => ... in set APPEALABLE_VERDICTS`) | `UC11` (ЛР 1), стани `Rejected`/`Disqualified` (ЛР 5) |
| **П7** | `DisqualifySubmission` та повна операція `DisqualifySubmissionTotal` | *(розділено за статусами в `SubmissionStatus`)* | Навмисна відсутність `disqualify()` поза `Accepted`/`Rejected` (ЛР 5), `alt` у Сценарії Б (ЛР 6) |
| **П8** | `Ξ`-запит `ContestAcceptedSubmissions` | Явна функція `acceptedInContest` (+ неявна `largestSubmission`) | Передумова `UC18` (ЛР 1), `ScoreboardEntry` (ЛР 2) |

### 6.2. Відповідність діаграмі класів (ЛР 2)

| Елемент діаграми класів (`lab02_classes.puml`) | Відповідник у формальній специфікації | Коментар |
|---|---|---|
| Клас `Contest` | Базовий тип `CONTEST`, `dom contestStatus` | Зареєстровані контести платформи |
| `Contest.status: ContestStatus` | `contestStatus : CONTEST ⇸ CONTEST_STATUS` | Повний збіг 5 статусів |
| `Contest.maxSubmissionSizeKb: int` | `contestMaxSize : CONTEST ⇸ 1 .. MAX_CODE_SIZE_KB` | Уточнено діапазон `1..64` |
| Клас `Submission` | Базовий тип `SUBMISSION`, `dom subStatus` | Зареєстровані розв'язки |
| `Submission.status: SubmissionStatus` | `subStatus : SUBMISSION ⇸ SUBMISSION_STATUS` | Повний збіг 9 станів (із `Suspended`, ЛР 5) |
| `Submission.sourceCode: String` | `subCodeSize : SUBMISSION ⇸ 1 .. MAX_CODE_SIZE_KB` | **Розбіжність №1:** див. нижче |
| Асоціація `Contest "0..1" -- "0..*" Submission` | `subContest : SUBMISSION ⇸ CONTEST` + I4 | **Розбіжність №2:** див. нижче |
| Клас `Appeal` та `Appeal.status: AppealStatus` | Базовий тип `APPEAL`, `appealStatus` | Конструктори перейменовано (`Appeal*`) у Z/VDM-SL (Н3) |
| Асоціація `Submission "1" -- "0..1" Appeal` | `appealOf : APPEAL ⤔ SUBMISSION` | Ін'єкція точно моделює `1 -- 0..1` |
| `Submission.disqualify(reason)` | `DisqualifySubmission` / `DisqualifySubmissionTotal` | Повністю узгоджено з ЛР 5 і ЛР 6 Б |
| `Participant.submitSolution(...)`, `createAppeal(...)` | `SubmitSolution`, `CreateAppeal` | Узгоджено на рівні зміни стану `JudgeSystem` |

### 6.3. Виявлені розбіжності з UML-моделями попередніх робіт

1. **Відсутність похідного атрибута `/codeSizeKb` і поля контрольної точки `savedSubstate` у `Submission` (ЛР 2):** у `lab02_classes.puml` зберігається лише `sourceCode: String`, а для реалізації `Evaluating[H]` (ЛР 5) у БД необхідно зберігати `savedSubstate: SubmissionStatus [0..1]`. Обидва поля зафіксовано в `glossary.md` для реалізації в ЛР 11.
2. **Недостатня строгість асоціації `Contest` — `Submission` у ЛР 2:** множинність `0..1 -- 0..*` сама по собі не забороняє зв'язати `Submission` із контестом у стані `Draft` або `Scheduled`. Формальний інваріант I4 явно звузив допустиму область значень до `{Running, Frozen, Finished}`.
3. **Неявне обмеження на статус розв'язку при відкритті `Appeal` у ЛР 2 і ЛР 5:** діаграма класів допускала створення `Appeal` на будь-який `Submission` (включно з `Queued` чи `Accepted`). Інваріант I7 чітко обмежив `AppealOpen` виключно станами `{Rejected, Disqualified}`.

## 7. Перевірка відповідності вимогам завдання

| Вимога завдання ЛР 7 | Як виконано |
|---|---|
| ≥ 2 пов'язані сутності ЛР 2, клас із діаграмою станів ЛР 5, ≥ 5 правил (числове + міжсутнісне) | 3 сутності (`Submission`, `Contest`, `Appeal`), `Submission` із ЛР 5, 8 правил П1–П8 (числове П3, міжсутнісні П1, П2, П4, П6) |
| Z: ≥ 2 базові типи, ≥ 1 вільний тип (узгоджений із ЛР 5), аксіоматична константа | `[SUBMISSION, CONTEST, APPEAL]`, 3 вільні типи (`SUBMISSION_STATUS` з усіма 9 станами ЛР 5), `MAX_CODE_SIZE_KB = 64` |
| Z: схема стану (≥ 4 змінні, ≥ 4 рядки інваріанта, міжсутнісний рядок, правило структурою) | `JudgeSystem`: 8 змінних, 8 рядків інваріанта (I4, I6, I7 — міжсутнісні), П1/П2/П3/П5 виражено структурою (`⇸`, `⤔`, `1..64`) |
| Z: початковий стан, ≥ 4 операції (≥ 3 `Δ`, з них ≥ 2 переходи ЛР 5; ≥ 1 `Ξ`), повна операція з ≥ 2 помилками | `InitJudgeSystem`, 5 `Δ`-операцій (3 переходи ЛР 5: `SuspendEvaluation`, `ResumeEvaluation`, `DisqualifySubmission`), 1 `Ξ`-запит (`ContestAcceptedSubmissions`), `DisqualifySubmissionTotal` (3 помилкові схеми) |
| VDM-SL: тип з `inv`, `state` з `inv`/`init`, явна й неявна функції, ≥ 2 операції з `pre`/`post` | `CodeSizeKb`, `JudgeSystem`, `acceptedInContest`, `largestSubmission`, 3 операції (`SubmitSolution`, `SuspendEvaluation`, `ResumeEvaluation`) |
| Обов'язки доведення | ОД1 (початковий стан), ОД2 (`SubmitSolution`), ОД3 (`SuspendEvaluation`, `ResumeEvaluation`), ОД4 (обчислення передумови) |
| Простежуваність, ≥ 2 неоднозначності, ≥ 1 розбіжність, окремі файли | Розділи 2.2 (Н1–Н3) та 6 (таблиці + 3 розбіжності); файли `lab07_spec_z.txt`, `lab07_spec.vdmsl` |

## 8. Протокол використання ШІ

**Що запитувалося в ШІ:** після самостійного відбору фрагмента (`Submission`, `Contest`, `Appeal`), формулювання правил П1–П8 і побудови Z-схеми `JudgeSystem` доручити переклад специфікації в синтаксис VDM-SL та перевірку на пропуски рамки й конфлікти інваріантів.

**Що запропонував ШІ у чернетці та які дефекти виявлено й виправлено:**

| Дефект у чернетці ШІ | Категорія помилки | Як виправлено |
|---|---|---|
| У Z-типах для `APPEAL_STATUS` використав конструктор `Rejected`, який уже оголошено в `SUBMISSION_STATUS` | Синтаксична колізія імен у Z | Замінено конструктори на однозначні `AppealOpen`, `AppealApproved`, `AppealRejected` |
| У Z-операції `SuspendEvaluation` пропустив рівності рамки для `appealOf'` і `appealStatus'` | Порушення проблеми рамки в Z | Додано явні рівності `appealOf' = appealOf ∧ appealStatus' = appealStatus` (і перевірено всі 8 змінних у кожній `Δ`-операції) |
| У VDM-SL операціях `SubmitSolution` і `SuspendEvaluation` записав присвоєння послідовно через `;` без `atomic (...)` | Проміжне порушення інваріанта `state` | Обгорнуто групові оновлення в `atomic (...)`, щоб інваріант перевірявся після завершення всіх присвоєнь |
| У першій чернетці записав `subCodeSize s ≤ contestMaxSize c` в інваріант замість передумови `SubmitSolution`, а для `Appeal` заборонив будь-яку апеляцію на `Rejudging` замість лише `AppealOpen` | Семантично занадто сильний інваріант | Перенесено ліміт контесту в передумову (Н1), а I7 сформульовано через імплікацію `appealStatus a = AppealOpen ⇒ ...` (Н2) |

## 9. Висновки

Формальна специфікація критичного фрагмента `JudgeSystem` платформи `CodeArena` у Z-нотації (`lab07_spec_z.txt`) та VDM-SL (`lab07_spec.vdmsl`) дозволила математично точно закріпити 8 бізнес-правил, поєднавши три сутності з ЛР 2 (`Submission`, `Contest`, `Appeal`) та повний автомат станів `Submission` із ЛР 5 (включно з формалізацією псевдостану історії `Evaluating[H]` через змінну `savedSubstate`). Виконання обов'язків доведення ОД1–ОД4 підтвердило існування коректного початкового стану, збереження всіх 8 рядків інваріанта ключовими операціями та необхідність кожної умови передумови `SubmitSolution`.

Найбільшу практичну цінність формалізація дала на етапі виявлення прогалин у попередніх моделях: вона змусила чітко розмежувати платформну стелю розміру коду (інваріант) і змінний ліміт контесту (передумова), звузити допустимі стани контесту для сабмітів до `{Running, Frozen, Finished}`, обмежити відкриті апеляції станами `{Rejected, Disqualified}` і зафіксувати потребу в полі `savedSubstate` для реалізації механізму відновлення в ЛР 11.
