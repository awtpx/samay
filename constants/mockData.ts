export type SubjectName = string;

export type SubjectFilter = 'All' | SubjectName;

export type AssetCategory =
  | 'Lecture Notes'
  | 'Lab Manuals'
  | 'PYQs'
  | 'Assignments';

export type AssetCategoryFilter = 'All' | AssetCategory;

export type FileType =
  | 'PDF'
  | 'ZIP'
  | 'DOCX'
  | 'PPT'
  | 'VIDEO'
  | 'IMAGE'
  | 'FILE';
export type UploaderRole = 'Faculty' | 'CR';
export type UserRole = 'student' | 'cr_faculty' | 'admin';

export interface RoomMessage {
  id: string;
  roomId: string;
  senderId: string;
  senderName: string;
  senderRole: UserRole;
  body: string;
  createdAt: string;
}

export function inferFileTypeFromFile(
  fileName?: string | null,
  mimeType?: string | null
): FileType {
  const lowerName = (fileName || '').trim().toLowerCase();
  const lowerMime = (mimeType || '').trim().toLowerCase();

  if (lowerName.endsWith('.pdf') || lowerMime === 'application/pdf') {
    return 'PDF';
  }
  if (
    lowerName.endsWith('.zip') ||
    lowerName.endsWith('.rar') ||
    lowerName.endsWith('.7z') ||
    lowerMime.includes('zip')
  ) {
    return 'ZIP';
  }
  if (
    lowerName.endsWith('.ppt') ||
    lowerName.endsWith('.pptx') ||
    lowerName.endsWith('.pps') ||
    lowerName.endsWith('.ppsx') ||
    lowerName.endsWith('.pot') ||
    lowerName.endsWith('.potx') ||
    lowerName.endsWith('.odp') ||
    lowerName.endsWith('.otp') ||
    lowerName.endsWith('.key') ||
    lowerName.endsWith('.gslides') ||
    lowerMime.includes('presentation') ||
    lowerMime.includes('powerpoint') ||
    lowerMime.includes('keynote')
  ) {
    return 'PPT';
  }
  if (
    lowerName.endsWith('.mp4') ||
    lowerName.endsWith('.m4v') ||
    lowerName.endsWith('.mov') ||
    lowerName.endsWith('.mkv') ||
    lowerName.endsWith('.webm') ||
    lowerName.endsWith('.avi') ||
    lowerName.endsWith('.3gp') ||
    lowerName.endsWith('.wmv') ||
    lowerName.endsWith('.flv') ||
    lowerName.endsWith('.mpeg') ||
    lowerName.endsWith('.mpg') ||
    lowerName.endsWith('.ts') ||
    lowerMime.startsWith('video/')
  ) {
    return 'VIDEO';
  }
  if (
    lowerName.endsWith('.png') ||
    lowerName.endsWith('.jpg') ||
    lowerName.endsWith('.jpeg') ||
    lowerName.endsWith('.webp') ||
    lowerName.endsWith('.gif') ||
    lowerName.endsWith('.heic') ||
    lowerName.endsWith('.heif') ||
    lowerName.endsWith('.bmp') ||
    lowerName.endsWith('.svg') ||
    lowerName.endsWith('.avif') ||
    lowerName.endsWith('.tiff') ||
    lowerName.endsWith('.tif') ||
    lowerMime.startsWith('image/')
  ) {
    return 'IMAGE';
  }
  if (
    lowerName.endsWith('.doc') ||
    lowerName.endsWith('.docx') ||
    lowerMime.includes('wordprocessingml') ||
    lowerMime === 'application/msword'
  ) {
    return 'DOCX';
  }
  return 'FILE';
}

export function inferMimeTypeFromAsset(
  fileType: FileType,
  fileNameOrUrl?: string | null
): string {
  const lower = (fileNameOrUrl || '').split('?')[0].trim().toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.zip')) return 'application/zip';
  if (lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  if (lower.endsWith('.doc')) return 'application/msword';
  if (lower.endsWith('.pptx') || lower.endsWith('.ppsx') || lower.endsWith('.potx')) {
    return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
  }
  if (lower.endsWith('.ppt') || lower.endsWith('.pps') || lower.endsWith('.pot')) {
    return 'application/vnd.ms-powerpoint';
  }
  if (lower.endsWith('.odp')) return 'application/vnd.oasis.opendocument.presentation';
  if (lower.endsWith('.key')) return 'application/vnd.apple.keynote';
  if (lower.endsWith('.mp4') || lower.endsWith('.m4v')) return 'video/mp4';
  if (lower.endsWith('.mov')) return 'video/quicktime';
  if (lower.endsWith('.mkv')) return 'video/x-matroska';
  if (lower.endsWith('.webm')) return 'video/webm';
  if (lower.endsWith('.avi')) return 'video/x-msvideo';
  if (lower.endsWith('.3gp')) return 'video/3gpp';
  if (lower.endsWith('.wmv')) return 'video/x-ms-wmv';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.heic') || lower.endsWith('.heif')) return 'image/heic';
  if (lower.endsWith('.bmp')) return 'image/bmp';
  if (lower.endsWith('.svg')) return 'image/svg+xml';
  if (lower.endsWith('.avif')) return 'image/avif';
  if (lower.endsWith('.xlsx')) {
    return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  }
  if (lower.endsWith('.xls')) return 'application/vnd.ms-excel';
  if (lower.endsWith('.csv')) return 'text/csv';
  if (lower.endsWith('.txt')) return 'text/plain';

  switch (fileType) {
    case 'PDF':
      return 'application/pdf';
    case 'ZIP':
      return 'application/zip';
    case 'DOCX':
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    case 'PPT':
      return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    case 'VIDEO':
      return 'video/mp4';
    case 'IMAGE':
      return 'image/jpeg';
    default:
      return '*/*';
  }
}

export interface ClassRoom {
  id: string;
  roomName: string;
  semesterBadge: string;
  secretCode: string;
  createdAt: string;
}

export interface RoomParticipant {
  id: string;
  fullName: string;
  rollNumber: string;
  email: string;
  role: UserRole;
  roomId: string;
}

export interface RoomMember {
  id: string;
  fullName: string;
  rollNumber: string;
  role: UserRole;
  roomId: string;
  roomName?: string;
  roomCode?: string;
  semesterBadge?: string;
  batch?: string;
  program?: string;
  lastSeenAt?: string;
}

export interface CourseInfo {
  id?: string;
  roomId?: string;
  code: string;
  subject: SubjectName;
  shortLabel: string;
  instructor: string;
}

export interface DeadlineItem {
  id: string;
  roomId?: string;
  title: string;
  subject: SubjectName;
  courseCode: string;
  type: 'Assignment' | 'Lab' | 'Exam' | 'Quiz';
  dueAt: number;
  completed: boolean;
  postedBy: UploaderRole;
  description: string;
  submissionMode: string;
}

export interface DocumentPreviewPage {
  pageNumber: number;
  sectionTag: string;
  heading: string;
  body: string;
  bullets: string[];
  codeBlock?: string;
}

export interface AssetItem {
  id: string;
  roomId?: string;
  title: string;
  subject: SubjectName;
  courseCode: string;
  category: AssetCategory;
  fileType: FileType;
  uploaderRole: UploaderRole;
  uploaderName: string;
  sizeLabel: string;
  sizeMb: number;
  uploadedAt: string;
  offlineCached: boolean;
  pageCount: number;
  summary: string;
  storagePath?: string;
  fileUrl?: string;
  previewPages: DocumentPreviewPage[];
}

export interface AppPatchUpdate {
  id: string;
  versionLabel: string;
  title: string;
  message: string;
  downloadUrl: string;
  createdAt: string;
}

export type AdminPopupSeverity = 'info' | 'important' | 'urgent';

export interface AdminPopupMessage {
  id: string;
  title: string;
  message: string;
  severity: AdminPopupSeverity;
  targetRoomId?: string;
  targetUserId?: string;
  actionLabel?: string;
  actionUrl?: string;
  imageUrl?: string;
  imageStoragePath?: string;
  createdAt: string;
  source?: 'popups' | 'updates_fallback';
}

export const SUBJECT_FILTERS: SubjectFilter[] = [
  'All',
  'Cybersecurity',
  'Cloud Computing',
  'Computer Networks',
  'Mathematics',
];

export const ASSET_CATEGORIES: AssetCategoryFilter[] = [
  'All',
  'Lecture Notes',
  'Lab Manuals',
  'PYQs',
  'Assignments',
];

export const COURSES: CourseInfo[] = [
  {
    id: 'sub-cs301',
    roomId: 'room-cse-sem3',
    code: 'CS301',
    subject: 'Cybersecurity',
    shortLabel: 'Cybersec',
    instructor: 'Dr. R. Subramanian',
  },
  {
    id: 'sub-cs304',
    roomId: 'room-cse-sem3',
    code: 'CS304',
    subject: 'Cloud Computing',
    shortLabel: 'Cloud',
    instructor: 'Prof. N. Kulkarni',
  },
  {
    id: 'sub-cs302',
    roomId: 'room-cse-sem3',
    code: 'CS302',
    subject: 'Computer Networks',
    shortLabel: 'Networks',
    instructor: 'Dr. A. Deshmukh',
  },
  {
    id: 'sub-ma301',
    roomId: 'room-cse-sem3',
    code: 'MA301',
    subject: 'Mathematics',
    shortLabel: 'Math III',
    instructor: 'Prof. S. Iyer',
  },
];

export const SUBJECT_TO_CODE: Record<string, string> = {
  General: 'GEN',
  Cybersecurity: 'CS301',
  'Cloud Computing': 'CS304',
  'Computer Networks': 'CS302',
  Mathematics: 'MA301',
};

const NOW = Date.now();
const HOUR = 60 * 60 * 1000;
const MINUTE = 60 * 1000;
const DAY = 24 * HOUR;

export const INITIAL_DEADLINES: DeadlineItem[] = [
  {
    id: 'dl-1',
    title: 'Wireshark Packet Capture & TCP Flow Lab',
    subject: 'Computer Networks',
    courseCode: 'CS302',
    type: 'Lab',
    dueAt: NOW + 14 * HOUR + 22 * MINUTE + 45 * 1000,
    completed: false,
    postedBy: 'Faculty',
    description:
      'Capture HTTP/TLS handshake traces, annotate 3-way handshake sequence numbers, and attach exported .pcapng summary.',
    submissionMode: 'LMS Lab Portal (.pdf + .pcapng)',
  },
  {
    id: 'dl-2',
    title: 'Firewall ACL & Stateful NAT Ruleset',
    subject: 'Cybersecurity',
    courseCode: 'CS301',
    type: 'Assignment',
    dueAt: NOW + 20 * HOUR + 40 * MINUTE,
    completed: false,
    postedBy: 'CR',
    description:
      'Design least-privilege ingress/egress rules for DMZ web subnet and verify packet drop logs.',
    submissionMode: 'GitHub Classroom PR',
  },
  {
    id: 'dl-3',
    title: 'AWS IAM Least-Privilege & VPC Peering Brief',
    subject: 'Cloud Computing',
    courseCode: 'CS304',
    type: 'Assignment',
    dueAt: NOW + 2 * DAY + 5 * HOUR,
    completed: false,
    postedBy: 'Faculty',
    description:
      'Submit Terraform policy snippets and CIDR routing matrix for multi-AZ private subnets.',
    submissionMode: 'Canvas PDF Upload',
  },
  {
    id: 'dl-4',
    title: 'Mid-Sem Quiz 2: Graph Theory & Bayes Nets',
    subject: 'Mathematics',
    courseCode: 'MA301',
    type: 'Quiz',
    dueAt: NOW + 4 * DAY + 11 * HOUR,
    completed: false,
    postedBy: 'Faculty',
    description:
      'Covers planar graphs, Euler circuits, conditional independence, and posterior estimation.',
    submissionMode: 'In-Class CBT • LH-204',
  },
  {
    id: 'dl-5',
    title: 'AES-CBC & SHA-256 Avalanche Lab',
    subject: 'Cybersecurity',
    courseCode: 'CS301',
    type: 'Lab',
    dueAt: NOW - 1 * DAY,
    completed: true,
    postedBy: 'Faculty',
    description:
      'Benchmarked bit-flip propagation across 10 rounds of AES-128 and verified HMAC-SHA256 digests.',
    submissionMode: 'LMS Lab Portal',
  },
  {
    id: 'dl-6',
    title: 'Docker Multi-Stage Compose Stack',
    subject: 'Cloud Computing',
    courseCode: 'CS304',
    type: 'Lab',
    dueAt: NOW - 2 * DAY,
    completed: true,
    postedBy: 'CR',
    description:
      'Containerized FastAPI + Redis service with healthchecks and non-root runtime user.',
    submissionMode: 'GitHub Classroom PR',
  },
  {
    id: 'dl-7',
    title: 'VLSM Subnetting & CIDR Problem Set',
    subject: 'Computer Networks',
    courseCode: 'CS302',
    type: 'Assignment',
    dueAt: NOW - 3 * DAY,
    completed: true,
    postedBy: 'Faculty',
    description:
      'Allocated variable-length subnets across 6 campus departments with minimal address waste.',
    submissionMode: 'Canvas PDF Upload',
  },
];

export const INITIAL_ASSETS: AssetItem[] = [
  {
    id: 'as-1',
    title: 'Module 4: Transport Layer & TCP Congestion Control',
    subject: 'Computer Networks',
    courseCode: 'CS302',
    category: 'Lecture Notes',
    fileType: 'PDF',
    uploaderRole: 'Faculty',
    uploaderName: 'Dr. A. Deshmukh',
    sizeLabel: '4.2 MB',
    sizeMb: 4.2,
    uploadedAt: 'Today, 10:15 AM',
    offlineCached: true,
    pageCount: 3,
    summary:
      'Comprehensive slide deck covering AIMD, slow start, fast retransmit, CUBIC congestion windows, and BBR pacing.',
    previewPages: [
      {
        pageNumber: 1,
        sectionTag: 'CS302 • LECTURE 14',
        heading: 'TCP Congestion Window Dynamics',
        body: 'TCP balances link utilization and queue delay by dynamically adjusting cwnd based on packet loss and RTT feedback.',
        bullets: [
          'Slow Start: cwnd doubles every RTT until ssthresh is reached.',
          'Congestion Avoidance: linear growth (+1 MSS per RTT) under AIMD.',
          'Fast Recovery: triggered on 3 duplicate ACKs without full timeout.',
        ],
        codeBlock: 'cwnd = min(cwnd + MSS, rwnd)\nif dup_acks == 3: ssthresh = max(cwnd / 2, 2 * MSS)',
      },
      {
        pageNumber: 2,
        sectionTag: 'CS302 • LECTURE 14',
        heading: 'CUBIC vs Reno Throughput Curve',
        body: 'Modern Linux kernels default to TCP CUBIC, using a cubic function of elapsed time since the last congestion event.',
        bullets: [
          'Window growth becomes independent of RTT fairness bias.',
          'Plateau near W_max minimizes oscillation on high-BDP fiber links.',
          'BBR v2 estimates bottleneck bandwidth and min-RTT directly.',
        ],
      },
      {
        pageNumber: 3,
        sectionTag: 'CS302 • EXAM CHECKLIST',
        heading: 'Key Derivations for Mid-Sem',
        body: 'Expect one numerical trace comparing Tahoe, Reno, and NewReno over 12 transmission rounds.',
        bullets: [
          'Compute Bandwidth-Delay Product: BDP = Bandwidth × RTT.',
          'Calculate steady-state utilization: U = 0.75 × W_max / BDP.',
          'Identify exact round where timeout resets cwnd = 1 MSS.',
        ],
      },
    ],
  },
  {
    id: 'as-2',
    title: 'Lab 04 Manual: Wireshark & TLS 1.3 Inspection',
    subject: 'Computer Networks',
    courseCode: 'CS302',
    category: 'Lab Manuals',
    fileType: 'PDF',
    uploaderRole: 'Faculty',
    uploaderName: 'Dr. A. Deshmukh',
    sizeLabel: '2.8 MB',
    sizeMb: 2.8,
    uploadedAt: 'Yesterday',
    offlineCached: true,
    pageCount: 3,
    summary:
      'Step-by-step lab guide with display filter cheatsheet, SSLKEYLOGFILE setup, and grading rubric.',
    previewPages: [
      {
        pageNumber: 1,
        sectionTag: 'LAB MANUAL 04',
        heading: 'Environment & Capture Filters',
        body: 'Bind Wireshark to the active wireless/loopback interface and isolate port 443 traffic before running curl.',
        bullets: [
          'Capture filter: tcp port 443 and host example.edu',
          'Display filter: tcp.flags.syn == 1 || tls.handshake',
          'Verify relative sequence numbers in Preferences > Protocols > TCP.',
        ],
        codeBlock: 'SSLKEYLOGFILE=~/sslkeys.log curl -Iv https://portal.univ.edu',
      },
      {
        pageNumber: 2,
        sectionTag: 'LAB MANUAL 04',
        heading: 'Deliverables & Rubric (20 Marks)',
        body: 'Export the filtered packet slice and include annotated screenshots of ClientHello and ServerHello.',
        bullets: [
          '8 Marks: Accurate SEQ/ACK ladder diagram from capture.',
          '7 Marks: Cipher suite & ALPN negotiation breakdown.',
          '5 Marks: Clean .pcapng attachment under 5 MB.',
        ],
      },
      {
        pageNumber: 3,
        sectionTag: 'TROUBLESHOOTING',
        heading: 'Common TLS Decryption Pitfalls',
        body: 'Ensure browser instances are fully closed before launching with SSLKEYLOGFILE exported in the shell.',
        bullets: [
          'Disable QUIC/HTTP3 temporarily if inspecting pure TCP.',
          'Check Wireshark > TLS > (Pre)-Master-Secret log filename.',
        ],
      },
    ],
  },
  {
    id: 'as-3',
    title: 'End-Sem PYQ Bundle (2022–2025) + Solutions',
    subject: 'Cybersecurity',
    courseCode: 'CS301',
    category: 'PYQs',
    fileType: 'ZIP',
    uploaderRole: 'CR',
    uploaderName: 'Riya Verma (CR)',
    sizeLabel: '8.6 MB',
    sizeMb: 8.6,
    uploadedAt: '2 days ago',
    offlineCached: false,
    pageCount: 3,
    summary:
      'Compiled question papers with CR-verified solution keys for symmetric crypto, PKI, XSS/CSRF, and network defense.',
    previewPages: [
      {
        pageNumber: 1,
        sectionTag: 'ARCHIVE INDEX',
        heading: 'Included Question Papers & Keys',
        body: 'Contains 4 end-semester and 4 mid-semester papers formatted for quick revision.',
        bullets: [
          'CS301_EndSem_2025_Solved.pdf (18 pages)',
          'CS301_EndSem_2024_Solved.pdf (16 pages)',
          'CS301_MidSem_2023_2025_Merged.pdf (22 pages)',
        ],
      },
      {
        pageNumber: 2,
        sectionTag: 'HIGH-YIELD TOPICS',
        heading: 'Repeated Pattern Analysis',
        body: 'Over 65% of Part-B marks test applied protocol analysis rather than rote definitions.',
        bullets: [
          'RSA modular exponentiation & CRT speedup (appears every year).',
          'Mitigating CSRF via SameSite cookies + anti-CSRF tokens.',
          'Designing iptables stateful rules for multi-tier web apps.',
        ],
      },
      {
        pageNumber: 3,
        sectionTag: 'SAMPLE PROBLEM',
        heading: '2025 Q4(b): Diffie-Hellman MitM',
        body: 'Demonstrate how an active adversary intercepts g^a mod p and substitutes g^e mod p without authentication.',
        bullets: [
          'Show shared secrets K_AE and K_BE established separately.',
          'Explain why X.509 signed ephemeral keys prevent MitM.',
        ],
      },
    ],
  },
  {
    id: 'as-4',
    title: 'AWS VPC Peering & IAM Policy Templates',
    subject: 'Cloud Computing',
    courseCode: 'CS304',
    category: 'Assignments',
    fileType: 'DOCX',
    uploaderRole: 'Faculty',
    uploaderName: 'Prof. N. Kulkarni',
    sizeLabel: '1.4 MB',
    sizeMb: 1.4,
    uploadedAt: '3 days ago',
    offlineCached: false,
    pageCount: 2,
    summary:
      'Starter worksheet and architecture prompt for Assignment 3 on multi-VPC routing and IAM condition keys.',
    previewPages: [
      {
        pageNumber: 1,
        sectionTag: 'CS304 • ASSIGNMENT 3',
        heading: 'Architecture Requirements',
        body: 'Connect Production VPC (10.10.0.0/16) with Analytics VPC (10.20.0.0/16) without overlapping CIDR blocks.',
        bullets: [
          'Restrict S3 bucket access to aws:SourceVpce condition.',
          'Ensure no transitive routing assumptions across peering links.',
          'Include least-privilege IAM role trust policy JSON.',
        ],
        codeBlock: '"Condition": { "StringEquals": { "aws:PrincipalOrgID": "o-univcse3" } }',
      },
      {
        pageNumber: 2,
        sectionTag: 'SUBMISSION FORMAT',
        heading: 'Diagram & Verification Screenshots',
        body: 'Export architecture diagram from draw.io or Excalidraw and paste route table entries clearly.',
        bullets: [
          'Include Main Route Table and Private Subnet Route Table.',
          'Highlight Security Group ingress rules on port 5432.',
        ],
      },
    ],
  },
  {
    id: 'as-5',
    title: 'Kubernetes Pods, Services & HPA Architecture',
    subject: 'Cloud Computing',
    courseCode: 'CS304',
    category: 'Lecture Notes',
    fileType: 'PDF',
    uploaderRole: 'Faculty',
    uploaderName: 'Prof. N. Kulkarni',
    sizeLabel: '5.1 MB',
    sizeMb: 5.1,
    uploadedAt: '4 days ago',
    offlineCached: true,
    pageCount: 2,
    summary:
      'Annotated lecture slides explaining etcd state reconciliation, ClusterIP/NodePort routing, and horizontal pod autoscaling.',
    previewPages: [
      {
        pageNumber: 1,
        sectionTag: 'CS304 • MODULE 3',
        heading: 'Control Plane Reconciliation Loop',
        body: 'Controllers continuously watch desired spec in etcd and converge actual cluster state via kube-apiserver.',
        bullets: [
          'kube-scheduler binds unscheduled Pods via filtering & scoring.',
          'kube-proxy maintains iptables/IPVS rules for Service VIPs.',
          'HPA polls metrics-server every 15s to adjust replica count.',
        ],
      },
      {
        pageNumber: 2,
        sectionTag: 'CS304 • MODULE 3',
        heading: 'Resource Requests vs Limits',
        body: 'Understanding QoS classes (Guaranteed, Burstable, BestEffort) prevents unexpected OOMKill evictions.',
        bullets: [
          'Guaranteed: requests == limits for both CPU and memory.',
          'CPU is compressible (throttled); memory is incompressible.',
        ],
      },
    ],
  },
  {
    id: 'as-6',
    title: 'Graph Theory & Bayes Theorem Solved Sheet',
    subject: 'Mathematics',
    courseCode: 'MA301',
    category: 'Lecture Notes',
    fileType: 'PDF',
    uploaderRole: 'CR',
    uploaderName: 'Karan Mehta (CR)',
    sizeLabel: '3.3 MB',
    sizeMb: 3.3,
    uploadedAt: '5 days ago',
    offlineCached: false,
    pageCount: 2,
    summary:
      'Clean handwritten + LaTeX compiled revision notes for Quiz 2 covering Kuratowski theorem, chromatic polynomials, and Bayes nets.',
    previewPages: [
      {
        pageNumber: 1,
        sectionTag: 'MA301 • QUIZ 2 PREP',
        heading: 'Planarity & Euler Formula',
        body: 'For any connected planar simple graph with v >= 3 vertices, e <= 3v - 6 and v - e + f = 2.',
        bullets: [
          'K_5 has 5 vertices and 10 edges (> 3*5 - 6 = 9) => non-planar.',
          'K_3,3 has no triangles => e <= 2v - 4; 9 > 8 => non-planar.',
          'Chromatic number of any planar graph is at most 4.',
        ],
      },
      {
        pageNumber: 2,
        sectionTag: 'MA301 • PROBABILITY',
        heading: 'Bayesian Posterior Updates',
        body: 'Apply law of total probability in the denominator when conditioning across disjoint hypothesis partitions.',
        bullets: [
          'P(H|E) = P(E|H)P(H) / sum_i P(E|H_i)P(H_i)',
          'Verify normalization sum equals 1.000 before final rounding.',
        ],
      },
    ],
  },
  {
    id: 'as-7',
    title: 'Zero-Trust Threat Modeling Worksheet',
    subject: 'Cybersecurity',
    courseCode: 'CS301',
    category: 'Assignments',
    fileType: 'PDF',
    uploaderRole: 'Faculty',
    uploaderName: 'Dr. R. Subramanian',
    sizeLabel: '1.9 MB',
    sizeMb: 1.9,
    uploadedAt: '6 days ago',
    offlineCached: false,
    pageCount: 2,
    summary:
      'STRIDE threat modeling matrix template for evaluating campus SSO & API gateway trust boundaries.',
    previewPages: [
      {
        pageNumber: 1,
        sectionTag: 'CS301 • STRIDE TEMPLATE',
        heading: 'Trust Boundary Decomposition',
        body: 'Enumerate Spoofing, Tampering, Repudiation, Information Disclosure, DoS, and Elevation of Privilege per data flow.',
        bullets: [
          'Map every external API ingress to OAuth2 / OIDC JWT checks.',
          'Enforce short-lived mTLS certs between internal microservices.',
        ],
      },
      {
        pageNumber: 2,
        sectionTag: 'CS301 • MITIGATIONS',
        heading: 'Control Mapping',
        body: 'Pair each high-severity threat with a concrete preventive or detective control.',
        bullets: [
          'Rate limiting + WAF rules for credential stuffing protection.',
          'Append-only audit log signed with tamper-evident hash chain.',
        ],
      },
    ],
  },
];

export const STUDENT_PROFILE = {
  name: 'Aarav Sharma',
  rollNumber: '23CSE1042',
  program: 'B.Tech Computer Science & Engg.',
  semesterBadge: 'SEMESTER III • B.TECH CSE',
  batch: 'Batch B2 • Section A',
  email: 'aarav.23cse1042@univ.edu',
  cgpa: '9.14',
};

export const INITIAL_ROOMS: ClassRoom[] = [
  {
    id: 'room-cse-sem3',
    roomName: 'B.Tech CSE • Section A',
    semesterBadge: 'SEMESTER III • B.TECH CSE',
    secretCode: 'CSE-SEM3-2026',
    createdAt: '2026-08-10',
  },
  {
    id: 'room-cse-sem5',
    roomName: 'B.Tech CSE • Section B',
    semesterBadge: 'SEMESTER III • BATCH B2',
    secretCode: 'CSE-B2-7741',
    createdAt: '2026-08-12',
  },
];

export const INITIAL_PARTICIPANTS: RoomParticipant[] = [
  {
    id: 'p-1',
    fullName: 'Aarav Sharma',
    rollNumber: '23CSE1042',
    email: 'aarav.23cse1042@univ.edu',
    role: 'student',
    roomId: 'room-cse-sem3',
  },
  {
    id: 'p-2',
    fullName: 'Riya Verma',
    rollNumber: '23CSE1018',
    email: 'riya.23cse1018@univ.edu',
    role: 'cr_faculty',
    roomId: 'room-cse-sem3',
  },
  {
    id: 'p-3',
    fullName: 'Dr. R. Subramanian',
    rollNumber: 'FAC-CS301',
    email: 'r.subramanian@univ.edu',
    role: 'admin',
    roomId: 'room-cse-sem3',
  },
  {
    id: 'p-4',
    fullName: 'Karan Mehta',
    rollNumber: '23CSE1055',
    email: 'karan.23cse1055@univ.edu',
    role: 'student',
    roomId: 'room-cse-sem3',
  },
];
