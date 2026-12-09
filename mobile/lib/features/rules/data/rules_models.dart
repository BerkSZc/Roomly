/// Öneriyi yapan ya da oy veren kişi.
class RuleUser {
  const RuleUser({required this.id, required this.displayName});

  factory RuleUser.fromJson(Map<String, dynamic> json) => RuleUser(
    id: json['id'] as String,
    displayName: json['displayName'] as String,
  );

  final String id;
  final String displayName;
}

/// Önerinin durumu (spec 0008).
enum RuleStatus {
  pending('Pending', 'Oylamada'),
  accepted('Accepted', 'Kabul edildi'),
  rejected('Rejected', 'Reddedildi');

  const RuleStatus(this.json, this.label);
  final String json;
  final String label;

  static RuleStatus fromJson(String value) =>
      values.firstWhere((status) => status.json == value);
}

class RuleVote {
  const RuleVote({
    required this.user,
    required this.approve,
    required this.votedAt,
  });

  factory RuleVote.fromJson(Map<String, dynamic> json) => RuleVote(
    user: RuleUser.fromJson(json['user'] as Map<String, dynamic>),
    approve: json['approve'] as bool,
    votedAt: DateTime.parse(json['votedAt'] as String),
  );

  final RuleUser user;
  final bool approve;
  final DateTime votedAt;
}

/// Kural önerisi ve oy durumu (RULE-01).
class RuleProposal {
  const RuleProposal({
    required this.id,
    required this.text,
    required this.proposedBy,
    required this.createdAt,
    required this.status,
    required this.yesCount,
    required this.noCount,
    required this.memberCount,
    required this.votes,
    this.decidedAt,
    this.requiredYes,
    this.myVote,
  });

  factory RuleProposal.fromJson(Map<String, dynamic> json) => RuleProposal(
    id: json['id'] as String,
    text: json['text'] as String,
    proposedBy: RuleUser.fromJson(json['proposedBy'] as Map<String, dynamic>),
    createdAt: DateTime.parse(json['createdAt'] as String),
    status: RuleStatus.fromJson(json['status'] as String),
    decidedAt: json['decidedAt'] == null
        ? null
        : DateTime.parse(json['decidedAt'] as String),
    yesCount: json['yesCount'] as int,
    noCount: json['noCount'] as int,
    requiredYes: json['requiredYes'] as int?,
    memberCount: json['memberCount'] as int,
    myVote: json['myVote'] as bool?,
    votes: [
      for (final vote in json['votes'] as List<dynamic>)
        RuleVote.fromJson(vote as Map<String, dynamic>),
    ],
  );

  static const textMaxLength = 200;

  final String id;
  final String text;
  final RuleUser proposedBy;
  final DateTime createdAt;
  final RuleStatus status;
  final DateTime? decidedAt;
  final int yesCount;
  final int noCount;

  /// Yalnızca oylamadaki öneride dolu.
  final int? requiredYes;
  final int memberCount;

  /// Oturumdaki kullanıcının oyu; oy vermediyse `null`.
  final bool? myVote;
  final List<RuleVote> votes;

  bool get isPending => status == RuleStatus.pending;

  bool get canVote => isPending && myVote == null;
}

/// İstemci tarafı doğrulama (RULE-02); sunucu da aynı kuralı uygular.
String? validateRuleText(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty || text.length > RuleProposal.textMaxLength) {
    return 'Kural metni 1–${RuleProposal.textMaxLength} karakter olmalı.';
  }
  return null;
}

/// RULE-04: üyelerin yarısından fazlası.
int requiredYesFor(int memberCount) => memberCount ~/ 2 + 1;

/// RULE-04: çoğunluk sağlandıysa kabul, ulaşılamıyorsa ret.
RuleStatus evaluateVotes(int yes, int no, int memberCount) {
  final required = requiredYesFor(memberCount);
  if (yes >= required) return RuleStatus.accepted;
  if (no > memberCount - required) return RuleStatus.rejected;
  return RuleStatus.pending;
}
