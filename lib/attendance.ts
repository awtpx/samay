export interface SubjectComponent {
  id: string;
  label: string;
  attended: number;
  conducted: number;
  absent: number;
  percentage: number;
}

export interface SubjectAttendance {
  id: string;
  code: string;
  name: string;
  courseType?: string;
  attended: number;
  conducted: number;
  absent: number;
  dutyLeave: number;
  percentage: number;
  components?: SubjectComponent[];
}

export interface AttendanceSnapshot {
  userId: string;
  portalUrl: string;
  fetchedAt: number;
  semesterLabel?: string;
  studentName?: string;
  overallAttended: number;
  overallConducted: number;
  overallPercentage: number;
  subjects: SubjectAttendance[];
}

export interface SubjectSimDelta {
  attend: number;
  miss: number;
}

export interface GroupedSubjectComponent {
  simKey: string;
  label: string;
  code?: string;
  effectiveAttended: number;
  effectiveConducted: number;
  effectiveAbsent: number;
  percentage: number;
  simAttendDelta: number;
  simMissDelta: number;
}

export interface GroupedSubjectAttendance {
  groupKey: string;
  displayName: string;
  codes: string[];
  courseType?: string;
  attended: number;
  conducted: number;
  absent: number;
  dutyLeave: number;
  percentage: number;
  components: GroupedSubjectComponent[];
  hasSimulation: boolean;
}

export interface OverallEligibilityAdvice {
  eligible: boolean;
  percentage: number;
  classesCanSkip: number;
  classesToAttend: number;
  message: string;
}

export interface JointSubjectAdvice {
  status: 'eligible' | 'barred_subject' | 'blocked_overall' | 'borderline';
  canWriteExam: boolean;
  subjectEligible: boolean;
  overallEligible: boolean;
  classesCanSkip: number;
  classesToAttend: number;
  subjectSkipBudget: number;
  overallSkipBudget: number;
  cappedByOverall: boolean;
  badgeLabel: string;
  message: string;
}

export interface ExamEligibilitySummary {
  overallEligible: boolean;
  allSubjectsEligible: boolean;
  eligibleCount: number;
  totalCount: number;
  overallAdvice: OverallEligibilityAdvice;
  eligibleSubjects: GroupedSubjectAttendance[];
  barredSubjects: GroupedSubjectAttendance[];
  statusHeadline: string;
  statusDetail: string;
}

export interface RawExtractedComponent {
  label?: unknown;
  attended?: unknown;
  conducted?: unknown;
  absent?: unknown;
  percentage?: unknown;
}

export interface RawExtractedSubject {
  code?: unknown;
  name?: unknown;
  courseType?: unknown;
  attended?: unknown;
  conducted?: unknown;
  absent?: unknown;
  dutyLeave?: unknown;
  percentage?: unknown;
  components?: RawExtractedComponent[];
}

export interface RawExtractedPayload {
  portalUrl?: unknown;
  semesterLabel?: unknown;
  studentName?: unknown;
  overallAttended?: unknown;
  overallConducted?: unknown;
  overallPercentage?: unknown;
  subjects?: RawExtractedSubject[];
}

/**
 * Christ University exam eligibility rules:
 * - Overall attendance >= 85% (below 85% -> cannot write any exam)
 * - Per-subject aggregate >= 75% (below 75% -> barred from that subject only;
 *   if overall >= 85%, all other subjects >= 75% remain eligible)
 */
export const OVERALL_ELIGIBILITY_THRESHOLD = 85;
export const SUBJECT_ELIGIBILITY_THRESHOLD = 75;
export const DEFAULT_ATTENDANCE_TARGET = SUBJECT_ELIGIBILITY_THRESHOLD;

export function calculatePercentage(attended: number, conducted: number): number {
  if (!Number.isFinite(attended) || !Number.isFinite(conducted) || conducted <= 0) {
    return 0;
  }
  const pct = (Math.max(0, attended) / conducted) * 100;
  return Math.round(pct * 100) / 100;
}

export function getThresholdMetrics(
  attended: number,
  conducted: number,
  thresholdPercent: number
): { eligible: boolean; classesCanSkip: number; classesToAttend: number } {
  const safeAttended = Number.isFinite(attended)
    ? Math.max(0, Math.round(attended))
    : 0;
  const safeConducted = Number.isFinite(conducted)
    ? Math.max(0, Math.round(conducted))
    : 0;
  const threshold = Number.isFinite(thresholdPercent)
    ? Math.min(99, Math.max(1, Math.round(thresholdPercent)))
    : SUBJECT_ELIGIBILITY_THRESHOLD;

  if (safeConducted === 0) {
    return { eligible: true, classesCanSkip: 0, classesToAttend: 0 };
  }

  const isEligible = safeAttended * 100 >= threshold * safeConducted;
  if (isEligible) {
    let canSkip = Math.max(
      0,
      Math.floor((safeAttended * 100) / threshold) - safeConducted
    );
    // Bounded +/-2 adjustment prevents floating-point rounding off-by-1 errors
    for (
      let i = 0;
      i < 2 && safeAttended * 100 >= threshold * (safeConducted + canSkip + 1);
      i += 1
    ) {
      canSkip += 1;
    }
    for (
      let i = 0;
      i < 2 &&
      canSkip > 0 &&
      safeAttended * 100 < threshold * (safeConducted + canSkip);
      i += 1
    ) {
      canSkip -= 1;
    }
    return { eligible: true, classesCanSkip: canSkip, classesToAttend: 0 };
  }

  const denom = 100 - threshold;
  let mustAttend = Math.max(
    1,
    Math.ceil((threshold * safeConducted - safeAttended * 100) / denom)
  );
  for (
    let i = 0;
    i < 2 &&
    (safeAttended + mustAttend) * 100 < threshold * (safeConducted + mustAttend);
    i += 1
  ) {
    mustAttend += 1;
  }
  for (
    let i = 0;
    i < 2 &&
    mustAttend > 1 &&
    (safeAttended + mustAttend - 1) * 100 >=
      threshold * (safeConducted + mustAttend - 1);
    i += 1
  ) {
    mustAttend -= 1;
  }
  return { eligible: false, classesCanSkip: 0, classesToAttend: mustAttend };
}

export function getOverallEligibilityAdvice(
  attended: number,
  conducted: number
): OverallEligibilityAdvice {
  const safeAttended = Math.max(0, Math.round(attended));
  const safeConducted = Math.max(0, Math.round(conducted));

  if (safeConducted === 0) {
    return {
      eligible: true,
      percentage: 0,
      classesCanSkip: 0,
      classesToAttend: 0,
      message: 'No classes yet',
    };
  }

  const percentage = calculatePercentage(safeAttended, safeConducted);
  const metrics = getThresholdMetrics(
    safeAttended,
    safeConducted,
    OVERALL_ELIGIBILITY_THRESHOLD
  );

  if (metrics.eligible) {
    return {
      eligible: true,
      percentage,
      classesCanSkip: metrics.classesCanSkip,
      classesToAttend: 0,
      message:
        metrics.classesCanSkip > 0
          ? `Skip buffer: ${metrics.classesCanSkip} overall`
          : 'At 85% edge — attend next',
    };
  }

  return {
    eligible: false,
    percentage,
    classesCanSkip: 0,
    classesToAttend: metrics.classesToAttend,
    message: `Attend ${metrics.classesToAttend} overall for 85%`,
  };
}

export function getSubjectJointAdvice(
  subject: Pick<GroupedSubjectAttendance, 'displayName' | 'attended' | 'conducted'>,
  overallAttended: number,
  overallConducted: number
): JointSubjectAdvice {
  const subjectMetrics = getThresholdMetrics(
    subject.attended,
    subject.conducted,
    SUBJECT_ELIGIBILITY_THRESHOLD
  );
  const overallAdvice = getOverallEligibilityAdvice(
    overallAttended,
    overallConducted
  );

  if (subject.conducted === 0) {
    return {
      status: overallAdvice.eligible ? 'eligible' : 'blocked_overall',
      canWriteExam: overallAdvice.eligible,
      subjectEligible: true,
      overallEligible: overallAdvice.eligible,
      classesCanSkip: 0,
      classesToAttend: 0,
      subjectSkipBudget: 0,
      overallSkipBudget: overallAdvice.classesCanSkip,
      cappedByOverall: false,
      badgeLabel: overallAdvice.eligible ? 'Eligible' : 'Hold',
      message: 'No classes yet',
    };
  }

  if (!overallAdvice.eligible) {
    if (!subjectMetrics.eligible) {
      return {
        status: 'barred_subject',
        canWriteExam: false,
        subjectEligible: false,
        overallEligible: false,
        classesCanSkip: 0,
        classesToAttend: subjectMetrics.classesToAttend,
        subjectSkipBudget: 0,
        overallSkipBudget: 0,
        cappedByOverall: false,
        badgeLabel: '<75%',
        message: `Attend ${subjectMetrics.classesToAttend} for 75%`,
      };
    }

    return {
      status: 'blocked_overall',
      canWriteExam: false,
      subjectEligible: true,
      overallEligible: false,
      classesCanSkip: 0,
      classesToAttend: 0,
      subjectSkipBudget: subjectMetrics.classesCanSkip,
      overallSkipBudget: 0,
      cappedByOverall: true,
      badgeLabel: 'Hold',
      message: `Hold • Overall <85%`,
    };
  }

  if (!subjectMetrics.eligible) {
    const k = subjectMetrics.classesToAttend;
    return {
      status: 'barred_subject',
      canWriteExam: false,
      subjectEligible: false,
      overallEligible: true,
      classesCanSkip: 0,
      classesToAttend: k,
      subjectSkipBudget: 0,
      overallSkipBudget: overallAdvice.classesCanSkip,
      cappedByOverall: false,
      badgeLabel: '<75%',
      message: `Attend ${k} for 75%`,
    };
  }

  const safeToSkip = Math.min(
    subjectMetrics.classesCanSkip,
    overallAdvice.classesCanSkip
  );
  const cappedByOverall =
    overallAdvice.classesCanSkip < subjectMetrics.classesCanSkip;

  if (safeToSkip <= 0) {
    return {
      status: 'borderline',
      canWriteExam: true,
      subjectEligible: true,
      overallEligible: true,
      classesCanSkip: 0,
      classesToAttend: 0,
      subjectSkipBudget: subjectMetrics.classesCanSkip,
      overallSkipBudget: overallAdvice.classesCanSkip,
      cappedByOverall,
      badgeLabel: 'Eligible',
      message: `On edge — don't skip`,
    };
  }

  return {
    status: 'eligible',
    canWriteExam: true,
    subjectEligible: true,
    overallEligible: true,
    classesCanSkip: safeToSkip,
    classesToAttend: 0,
    subjectSkipBudget: subjectMetrics.classesCanSkip,
    overallSkipBudget: overallAdvice.classesCanSkip,
    cappedByOverall,
    badgeLabel: 'Eligible',
    message: cappedByOverall
      ? `Skip ${safeToSkip} (85% cap)`
      : `Skip up to ${safeToSkip}`,
  };
}

export function evaluateExamEligibility(
  groupedSubjects: GroupedSubjectAttendance[],
  overallAttended: number,
  overallConducted: number
): ExamEligibilitySummary {
  const overallAdvice = getOverallEligibilityAdvice(
    overallAttended,
    overallConducted
  );

  const barredSubjects = groupedSubjects.filter(
    (s) =>
      s.conducted > 0 &&
      !getThresholdMetrics(
        s.attended,
        s.conducted,
        SUBJECT_ELIGIBILITY_THRESHOLD
      ).eligible
  );

  const eligibleSubjects = overallAdvice.eligible
    ? groupedSubjects.filter(
        (s) =>
          s.conducted === 0 ||
          getThresholdMetrics(
            s.attended,
            s.conducted,
            SUBJECT_ELIGIBILITY_THRESHOLD
          ).eligible
      )
    : [];

  const totalCount = groupedSubjects.length;
  const eligibleCount = eligibleSubjects.length;
  const allSubjectsEligible = barredSubjects.length === 0;

  let statusHeadline = '';
  let statusDetail = '';

  if (!overallAdvice.eligible) {
    statusHeadline = 'Blocked (Overall <85%)';
    statusDetail = `Need ${overallAdvice.classesToAttend} overall classes to unlock exams`;
  } else if (allSubjectsEligible) {
    statusHeadline = `All ${totalCount} Eligible`;
    statusDetail =
      overallAdvice.classesCanSkip > 0
        ? `Skip buffer: ${overallAdvice.classesCanSkip} classes`
        : 'At 85% edge — attend next';
  } else {
    statusHeadline = `${eligibleCount}/${totalCount} Eligible`;
    statusDetail = `${barredSubjects.length} below 75% (barred for those only)`;
  }

  return {
    overallEligible: overallAdvice.eligible,
    allSubjectsEligible,
    eligibleCount,
    totalCount,
    overallAdvice,
    eligibleSubjects,
    barredSubjects,
    statusHeadline,
    statusDetail,
  };
}

function detectComponentLabel(subject: SubjectAttendance): string {
  const haystack = `${subject.name} ${subject.code} ${subject.courseType ?? ''}`.toLowerCase();
  if (
    /\b(practical|prac|lab|laboratory|workshop)\b/.test(haystack) ||
    /[0-9][pl]$/i.test(subject.code.trim())
  ) {
    return 'Practical';
  }
  if (/\b(theory|lecture)\b/.test(haystack) || /[0-9]t$/i.test(subject.code.trim())) {
    return 'Theory';
  }
  return 'Theory';
}

function resolveSplitRowGroupKey(subject: SubjectAttendance): {
  groupKey: string;
  displayName: string;
} {
  const stripped = subject.name
    .replace(/\((theory|practical|prac|lab|laboratory|t|p|l)\)/gi, '')
    .replace(/[-–:\s]+(theory|practical|prac|lab|laboratory)$/gi, '')
    .replace(/\s+/g, ' ')
    .trim();

  const displayName = stripped || subject.name;
  return {
    groupKey: `course:${displayName.toLowerCase()}`,
    displayName,
  };
}

export function groupSubjectsIntoAggregates(
  subjects: SubjectAttendance[],
  simMap: Record<string, SubjectSimDelta> = {}
): GroupedSubjectAttendance[] {
  const buckets = new Map<
    string,
    {
      displayName: string;
      codes: Set<string>;
      courseType?: string;
      components: GroupedSubjectComponent[];
      parentLevelSim?: GroupedSubjectComponent;
    }
  >();

  for (const subject of subjects) {
    if (subject.components && subject.components.length > 0) {
      const components: GroupedSubjectComponent[] = subject.components.map(
        (comp, idx) => {
          const simKey = comp.id || `${subject.id}::comp::${idx}`;
          const sim = simMap[simKey] ?? { attend: 0, miss: 0 };
          const effectiveAttended = Math.max(0, comp.attended + sim.attend);
          const effectiveConducted = Math.max(
            0,
            comp.conducted + sim.attend + sim.miss
          );
          const effectiveAbsent = Math.max(0, comp.absent + sim.miss);
          const pct =
            effectiveConducted > 0
              ? calculatePercentage(effectiveAttended, effectiveConducted)
              : comp.percentage;
          return {
            simKey,
            label: comp.label,
            code: subject.code || undefined,
            effectiveAttended,
            effectiveConducted,
            effectiveAbsent,
            percentage: pct,
            simAttendDelta: sim.attend,
            simMissDelta: sim.miss,
          };
        }
      );

      const deltaAttend = components.reduce((s, c) => s + c.simAttendDelta, 0);
      const deltaMiss = components.reduce((s, c) => s + c.simMissDelta, 0);
      const totalAttended = Math.max(
        0,
        subject.attended + subject.dutyLeave + deltaAttend
      );
      const totalConducted = Math.max(
        0,
        subject.conducted + deltaAttend + deltaMiss
      );
      const totalAbsent = Math.max(0, subject.absent + deltaMiss);
      const percentage =
        totalConducted > 0
          ? calculatePercentage(totalAttended, totalConducted)
          : subject.percentage;

      buckets.set(`parent:${subject.id}`, {
        displayName: subject.name,
        codes: new Set(subject.code ? [subject.code] : []),
        courseType: subject.courseType || 'Multiple Types',
        components,
        parentLevelSim: {
          simKey: subject.id,
          label: subject.courseType || 'Course',
          code: subject.code || undefined,
          effectiveAttended: totalAttended,
          effectiveConducted: totalConducted,
          effectiveAbsent: totalAbsent,
          percentage,
          simAttendDelta: deltaAttend,
          simMissDelta: deltaMiss,
        },
      });
      continue;
    }

    const { groupKey, displayName } = resolveSplitRowGroupKey(subject);
    const sim = simMap[subject.id] ?? { attend: 0, miss: 0 };
    const effectiveAttended = Math.max(
      0,
      subject.attended + subject.dutyLeave + sim.attend
    );
    const effectiveConducted = Math.max(
      0,
      subject.conducted + sim.attend + sim.miss
    );
    const effectiveAbsent = Math.max(0, subject.absent + sim.miss);
    const componentPct =
      effectiveConducted > 0
        ? calculatePercentage(effectiveAttended, effectiveConducted)
        : subject.percentage;

    let bucket = buckets.get(groupKey);
    if (!bucket) {
      bucket = {
        displayName,
        codes: new Set<string>(),
        courseType: subject.courseType,
        components: [],
      };
      buckets.set(groupKey, bucket);
    }

    if (subject.code) {
      bucket.codes.add(subject.code);
    }

    bucket.components.push({
      simKey: subject.id,
      label: detectComponentLabel(subject),
      code: subject.code || undefined,
      effectiveAttended,
      effectiveConducted,
      effectiveAbsent,
      percentage: componentPct,
      simAttendDelta: sim.attend,
      simMissDelta: sim.miss,
    });
  }

  const grouped: GroupedSubjectAttendance[] = [];

  for (const [groupKey, bucket] of buckets.entries()) {
    if (bucket.parentLevelSim) {
      grouped.push({
        groupKey,
        displayName: bucket.displayName,
        codes: Array.from(bucket.codes),
        courseType: bucket.courseType,
        attended: bucket.parentLevelSim.effectiveAttended,
        conducted: bucket.parentLevelSim.effectiveConducted,
        absent: bucket.parentLevelSim.effectiveAbsent,
        dutyLeave: 0,
        percentage: bucket.parentLevelSim.percentage,
        components: bucket.components,
        hasSimulation:
          bucket.parentLevelSim.simAttendDelta !== 0 ||
          bucket.parentLevelSim.simMissDelta !== 0,
      });
      continue;
    }

    if (bucket.components.length > 1) {
      bucket.components.sort((a, b) => {
        const rank = (l: string) =>
          l.toLowerCase().includes('theory') ? 0 : 1;
        return rank(a.label) - rank(b.label);
      });
    }

    const totalAttended = bucket.components.reduce(
      (sum, c) => sum + c.effectiveAttended,
      0
    );
    const totalConducted = bucket.components.reduce(
      (sum, c) => sum + c.effectiveConducted,
      0
    );
    const totalAbsent = bucket.components.reduce(
      (sum, c) => sum + c.effectiveAbsent,
      0
    );
    const hasSimulation = bucket.components.some(
      (c) => c.simAttendDelta !== 0 || c.simMissDelta !== 0
    );

    const percentage =
      totalConducted > 0
        ? calculatePercentage(totalAttended, totalConducted)
        : bucket.components[0]?.percentage ?? 0;

    grouped.push({
      groupKey,
      displayName: bucket.displayName,
      codes: Array.from(bucket.codes),
      courseType:
        bucket.components.length > 1
          ? 'Multiple Types'
          : bucket.courseType,
      attended: totalAttended,
      conducted: totalConducted,
      absent: totalAbsent,
      dutyLeave: 0,
      percentage,
      components: bucket.components,
      hasSimulation,
    });
  }

  return grouped;
}

function toSafeNumber(value: unknown): number | null {
  if (typeof value === 'number' && Number.isFinite(value)) {
    return value;
  }
  if (typeof value === 'string') {
    const cleaned = value.replace(/[^0-9.\-]/g, '');
    if (!cleaned) return null;
    const parsed = Number(cleaned);
    return Number.isFinite(parsed) ? parsed : null;
  }
  return null;
}

const MAX_ATTENDANCE_CLASSES = 20_000;
const DEFAULT_PORTAL_URL = 'https://cue.christuniversity.in/main/attendence';

function clampAttendanceCount(value: number): number {
  if (!Number.isFinite(value)) return 0;
  return Math.min(MAX_ATTENDANCE_CLASSES, Math.max(0, Math.round(value)));
}

function sanitizePortalUrl(value: unknown): string {
  const raw = toSafeString(value);
  if (!raw || !/^https?:\/\//i.test(raw) || /[\u0000-\u001F\u007F]/.test(raw)) {
    return DEFAULT_PORTAL_URL;
  }
  try {
    const parsed = new URL(raw);
    if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
      return parsed.toString();
    }
  } catch {
    // Fall back to default portal URL
  }
  return DEFAULT_PORTAL_URL;
}

function toSafeString(value: unknown): string {
  return typeof value === 'string' ? value.replace(/\s+/g, ' ').trim() : '';
}

export function normalizeAttendanceSnapshot(
  raw: RawExtractedPayload,
  userId: string
): AttendanceSnapshot | null {
  const rawSubjects = Array.isArray(raw.subjects) ? raw.subjects : [];
  const subjects: SubjectAttendance[] = [];
  const seenKeys = new Set<string>();

  for (let i = 0; i < rawSubjects.length; i += 1) {
    const item = rawSubjects[i];
    if (!item || typeof item !== 'object') continue;

    const rawName = toSafeString(item.name);
    const rawCode = toSafeString(item.code);
    const courseType = toSafeString(item.courseType) || undefined;
    const name = rawName || rawCode;
    if (!name) continue;

    if (/^[↳└├]/.test(name)) continue;

    const conductedVal = toSafeNumber(item.conducted);
    const attendedVal = toSafeNumber(item.attended);
    const absentVal = toSafeNumber(item.absent);
    const dutyVal = toSafeNumber(item.dutyLeave) ?? 0;
    const pctVal = toSafeNumber(item.percentage);

    if (conductedVal === null && attendedVal === null && pctVal === null) {
      continue;
    }

    const conducted = clampAttendanceCount(conductedVal ?? 0);
    const attended = clampAttendanceCount(attendedVal ?? 0);
    const dutyLeave = clampAttendanceCount(dutyVal);
    const absent = clampAttendanceCount(
      absentVal ?? Math.max(0, conducted - attended)
    );
    const effectiveAttended = attended + dutyLeave;
    const percentage =
      conducted > 0
        ? calculatePercentage(effectiveAttended, conducted)
        : Math.max(0, Math.min(100, pctVal ?? 0));

    const dedupeKey = `${rawCode.toLowerCase()}::${name.toLowerCase()}`;
    if (seenKeys.has(dedupeKey)) continue;
    seenKeys.add(dedupeKey);

    const rawComponents = Array.isArray(item.components) ? item.components : [];
    const components: SubjectComponent[] = [];
    for (let c = 0; c < rawComponents.length; c += 1) {
      const comp = rawComponents[c];
      if (!comp || typeof comp !== 'object') continue;
      const compLabel = toSafeString(comp.label) || `Part ${c + 1}`;
      const compCond = clampAttendanceCount(toSafeNumber(comp.conducted) ?? 0);
      const compAtt = clampAttendanceCount(toSafeNumber(comp.attended) ?? 0);
      const compAbs = clampAttendanceCount(
        toSafeNumber(comp.absent) ?? Math.max(0, compCond - compAtt)
      );
      const compPct =
        compCond > 0
          ? calculatePercentage(compAtt, compCond)
          : Math.max(0, Math.min(100, toSafeNumber(comp.percentage) ?? 0));
      components.push({
        id: `${rawCode || `course-${i}`}::comp-${c}`,
        label: compLabel,
        attended: compAtt,
        conducted: compCond,
        absent: compAbs,
        percentage: compPct,
      });
    }

    subjects.push({
      id: rawCode ? `${rawCode}-${i}` : `course-${i}`,
      code: rawCode,
      name,
      courseType,
      attended,
      conducted,
      absent,
      dutyLeave,
      percentage,
      components: components.length > 0 ? components : undefined,
    });
  }

  if (subjects.length === 0) {
    return null;
  }

  const summedConducted = subjects.reduce((sum, s) => sum + s.conducted, 0);
  const summedAttended = subjects.reduce(
    (sum, s) => sum + s.attended + s.dutyLeave,
    0
  );

  const overallConducted = clampAttendanceCount(
    toSafeNumber(raw.overallConducted) ?? summedConducted
  );
  const overallAttended = clampAttendanceCount(
    toSafeNumber(raw.overallAttended) ?? summedAttended
  );
  const overallPercentage =
    overallConducted > 0
      ? calculatePercentage(overallAttended, overallConducted)
      : Math.max(0, Math.min(100, toSafeNumber(raw.overallPercentage) ?? 0));

  const semesterLabel = toSafeString(raw.semesterLabel) || undefined;
  const studentName = toSafeString(raw.studentName) || undefined;
  const portalUrl = sanitizePortalUrl(raw.portalUrl);

  return {
    userId,
    portalUrl,
    fetchedAt: Date.now(),
    semesterLabel,
    studentName,
    overallAttended,
    overallConducted,
    overallPercentage,
    subjects,
  };
}

export function parseManualAttendanceInput(
  input: string,
  userId: string
): AttendanceSnapshot | null {
  const trimmed = input.trim();
  if (!trimmed) return null;

  if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
    try {
      const parsed = JSON.parse(trimmed) as
        | RawExtractedPayload
        | RawExtractedSubject[];
      const payload: RawExtractedPayload = Array.isArray(parsed)
        ? { subjects: parsed }
        : parsed;
      return normalizeAttendanceSnapshot(payload, userId);
    } catch {
      // fall through
    }
  }

  const lines = trimmed
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter(Boolean);

  const subjects: RawExtractedSubject[] = [];

  for (const line of lines) {
    const parts = line
      .split(/\t|,|\|/)
      .map((p) => p.trim())
      .filter(Boolean);

    if (parts.length < 3) continue;

    const ratioIdx = parts.findIndex((p) => /^\d+\s*\/\s*\d+$/.test(p));
    if (ratioIdx !== -1) {
      const [attStr, condStr] = parts[ratioIdx].split('/').map((s) => s.trim());
      const labelParts = parts.slice(0, ratioIdx);
      subjects.push({
        code: labelParts.length > 1 ? labelParts[0] : '',
        name: labelParts.length > 1 ? labelParts.slice(1).join(' ') : labelParts[0],
        attended: Number(attStr),
        conducted: Number(condStr),
      });
      continue;
    }

    const numericIndices: number[] = [];
    parts.forEach((p, idx) => {
      if (/^\d+(?:\.\d+)?%?$/.test(p)) {
        numericIndices.push(idx);
      }
    });

    if (numericIndices.length >= 2) {
      const firstNumIdx = numericIndices[0];
      const labelParts = parts.slice(0, firstNumIdx);
      if (labelParts.length === 0) continue;

      const nums = numericIndices
        .map((idx) => Number(parts[idx].replace('%', '')))
        .filter((n) => Number.isFinite(n));

      if (nums.length >= 2) {
        const a = Math.round(nums[0]);
        const b = Math.round(nums[1]);
        const attended = Math.min(a, b);
        const conducted = Math.max(a, b);
        subjects.push({
          code: labelParts.length > 1 ? labelParts[0] : '',
          name:
            labelParts.length > 1
              ? labelParts.slice(1).join(' ')
              : labelParts[0],
          attended,
          conducted,
        });
      }
    }
  }

  if (subjects.length === 0) return null;
  return normalizeAttendanceSnapshot(
    { portalUrl: 'https://cue.christuniversity.in/main/attendence', subjects },
    userId
  );
}
