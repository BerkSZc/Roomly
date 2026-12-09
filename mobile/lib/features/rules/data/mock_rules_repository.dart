import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import '../../auth/data/auth_repository.dart';
import 'rules_models.dart';
import 'rules_repository.dart';

/// `USE_MOCK=true` iken bellekte çalışan oylama. Demo alanı 4 üyeli sayılır ve
/// örnek önerilerle başlar; diğer alanlar tek üyelidir.
class MockRulesRepository implements RulesRepository {
  MockRulesRepository(this._auth);
  final AuthRepository _auth;

  static const _ece = RuleUser(id: 'mock-user-ece', displayName: 'Ece Yılmaz');
  static const _mert = RuleUser(id: 'mock-user-mert', displayName: 'Mert Kaya');
  static const _zeynep = RuleUser(
    id: 'mock-user-zeynep',
    displayName: 'Zeynep Ak',
  );

  final _rules = <String, List<_MockRule>>{};
  int _nextId = 0;

  @override
  Future<List<RuleProposal>> list(String groupId) async {
    final me = await _member(groupId);
    final rules = [for (final rule in _rulesOf(groupId)) _toProposal(rule, me)];
    return rules..sort(_compare);
  }

  @override
  Future<RuleProposal> propose(String groupId, String text) async {
    final me = await _member(groupId);
    final now = DateTime.now().toUtc();
    final rule = _MockRule(
      id: 'mock-rule-${++_nextId}',
      text: text.trim(),
      proposedBy: _person(me),
      createdAt: now,
      votes: [RuleVote(user: _person(me), approve: true, votedAt: now)],
    );
    _decide(rule, _memberCount(groupId), now);
    _rulesOf(groupId).add(rule);
    return _toProposal(rule, me);
  }

  @override
  Future<RuleProposal> vote(String groupId, String ruleId, bool approve) async {
    final me = await _member(groupId);
    final rule = _rulesOf(groupId).firstWhere(
      (r) => r.id == ruleId,
      orElse: () => throw const ApiException(
        code: 'RULE_NOT_FOUND',
        message: 'Kural önerisi bulunamadı.',
        status: 404,
      ),
    );
    if (rule.status != RuleStatus.pending) {
      throw const ApiException(
        code: 'RULE_NOT_PENDING',
        message: 'Bu önerinin oylaması sonuçlandı.',
        status: 409,
      );
    }
    if (rule.votes.any((v) => v.user.id == me.id)) {
      throw const ApiException(
        code: 'ALREADY_VOTED',
        message: 'Bu öneriye zaten oy verdin.',
        status: 409,
      );
    }
    final now = DateTime.now().toUtc();
    rule.votes.add(RuleVote(user: _person(me), approve: approve, votedAt: now));
    _decide(rule, _memberCount(groupId), now);
    return _toProposal(rule, me);
  }

  Future<CurrentUser> _member(String groupId) async {
    final me = await _auth.me();
    if (me.group?.id != groupId) {
      throw const ApiException(
        code: 'SPACE_NOT_FOUND',
        message: 'Yaşam alanı bulunamadı.',
        status: 404,
      );
    }
    return me;
  }

  static bool _isDemo(String groupId) =>
      groupId == MockAuthRepository.demoGroup.id;

  int _memberCount(String groupId) => _isDemo(groupId) ? 4 : 1;

  List<_MockRule> _rulesOf(String groupId) =>
      _rules.putIfAbsent(groupId, () => _isDemo(groupId) ? _seed() : []);

  static void _decide(_MockRule rule, int memberCount, DateTime now) {
    final yes = rule.votes.where((v) => v.approve).length;
    rule.status = evaluateVotes(yes, rule.votes.length - yes, memberCount);
    if (rule.status != RuleStatus.pending) rule.decidedAt = now;
  }

  RuleProposal _toProposal(_MockRule rule, CurrentUser me) {
    final members = _memberCount(me.group!.id);
    final yes = rule.votes.where((v) => v.approve).length;
    final mine = rule.votes.where((v) => v.user.id == me.id);
    return RuleProposal(
      id: rule.id,
      text: rule.text,
      proposedBy: rule.proposedBy,
      createdAt: rule.createdAt,
      status: rule.status,
      decidedAt: rule.decidedAt,
      yesCount: yes,
      noCount: rule.votes.length - yes,
      requiredYes: rule.status == RuleStatus.pending
          ? requiredYesFor(members)
          : null,
      memberCount: members,
      myVote: mine.isEmpty ? null : mine.first.approve,
      votes: List.unmodifiable(rule.votes),
    );
  }

  /// RULE-01 sırası: önce oylamadakiler (yeniden eskiye), sonra sonuçlananlar.
  static int _compare(RuleProposal a, RuleProposal b) {
    if (a.isPending != b.isPending) return a.isPending ? -1 : 1;
    if (a.isPending) return b.createdAt.compareTo(a.createdAt);
    return b.decidedAt!.compareTo(a.decidedAt!);
  }

  static RuleUser _person(CurrentUser user) =>
      RuleUser(id: user.id, displayName: user.displayName);

  static List<_MockRule> _seed() {
    final now = DateTime.now().toUtc();
    DateTime ago(int hours) => now.subtract(Duration(hours: hours));
    RuleVote vote(RuleUser user, bool approve, int hours) =>
        RuleVote(user: user, approve: approve, votedAt: ago(hours));
    return [
      _MockRule(
        id: 'mock-rule-seed-1',
        text: "22:00'den sonra sessizlik",
        proposedBy: _ece,
        createdAt: ago(5),
        votes: [vote(_ece, true, 5), vote(_mert, true, 4)],
      ),
      _MockRule(
        id: 'mock-rule-seed-2',
        text: 'Bulaşıklar aynı gün yıkanır',
        proposedBy: _zeynep,
        createdAt: ago(50),
        status: RuleStatus.accepted,
        decidedAt: ago(40),
        votes: [
          vote(_zeynep, true, 50),
          vote(_ece, true, 45),
          vote(_mert, true, 40),
        ],
      ),
      _MockRule(
        id: 'mock-rule-seed-3',
        text: 'Ortak alanda sigara içilebilir',
        proposedBy: _mert,
        createdAt: ago(30),
        status: RuleStatus.rejected,
        decidedAt: ago(20),
        votes: [
          vote(_mert, true, 30),
          vote(_ece, false, 25),
          vote(_zeynep, false, 20),
        ],
      ),
    ];
  }
}

class _MockRule {
  _MockRule({
    required this.id,
    required this.text,
    required this.proposedBy,
    required this.createdAt,
    required this.votes,
    this.status = RuleStatus.pending,
    this.decidedAt,
  });

  final String id;
  final String text;
  final RuleUser proposedBy;
  final DateTime createdAt;
  final List<RuleVote> votes;
  RuleStatus status;
  DateTime? decidedAt;
}
