using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Npgsql;
using Roomly.Api.Features.Auth;
using Roomly.Api.Features.Groups;
using Roomly.Api.Features.Rules.Dtos;
using Roomly.Api.Infrastructure.Persistence;

namespace Roomly.Api.Features.Rules;

/// <summary>Öneri, önerenin adı ve verilen oylar (oy verenin adıyla).</summary>
public sealed record RuleRow(RuleProposal Proposal, RuleUser ProposedBy, IReadOnlyList<RuleVoteResponse> Votes);

public interface IRulesRepository
{
    Task<IDbContextTransaction> BeginAsync(CancellationToken ct);

    Task<List<RuleRow>> ListAsync(Guid groupId, CancellationToken ct);

    Task<RuleRow?> FindAsync(Guid groupId, Guid ruleId, CancellationToken ct);

    /// <summary>Öneriyi ve önerenin oyunu tek <c>SaveChanges</c> ile yazar.</summary>
    Task AddProposalAsync(RuleProposal proposal, RuleVote proposerVote, CancellationToken ct);

    /// <summary>Öneri satırını <c>FOR UPDATE</c> ile kilitler (RULE-07); başka alanın önerisi <c>null</c>.</summary>
    Task<RuleProposal?> LockAsync(Guid groupId, Guid ruleId, CancellationToken ct);

    Task<bool> HasVotedAsync(Guid ruleId, Guid userId, CancellationToken ct);

    /// <summary>Aynı kullanıcının oyu zaten varsa <c>false</c> (<c>pk_rule_votes</c>).</summary>
    Task<bool> AddVoteAsync(RuleVote vote, CancellationToken ct);

    Task<(int Yes, int No)> CountVotesAsync(Guid ruleId, CancellationToken ct);

    Task<int> CountMembersAsync(Guid groupId, CancellationToken ct);

    Task DecideAsync(Guid ruleId, RuleStatus status, DateTimeOffset now, CancellationToken ct);
}

public sealed class RulesRepository(AppDbContext db) : IRulesRepository
{
    public Task<IDbContextTransaction> BeginAsync(CancellationToken ct) => db.Database.BeginTransactionAsync(ct);

    public Task<List<RuleRow>> ListAsync(Guid groupId, CancellationToken ct) =>
        LoadAsync(db.Set<RuleProposal>().Where(r => r.GroupId == groupId), ct);

    public async Task<RuleRow?> FindAsync(Guid groupId, Guid ruleId, CancellationToken ct) =>
        (await LoadAsync(db.Set<RuleProposal>().Where(r => r.GroupId == groupId && r.Id == ruleId), ct))
        .SingleOrDefault();

    public async Task AddProposalAsync(RuleProposal proposal, RuleVote proposerVote, CancellationToken ct)
    {
        db.AddRange(proposal, proposerVote);
        await db.SaveChangesAsync(ct);
    }

    public async Task<RuleProposal?> LockAsync(Guid groupId, Guid ruleId, CancellationToken ct)
    {
        // ToListAsync: EF sorguyu alt sorguya sarmadan olduğu gibi gönderir.
        var rows = await db.Set<RuleProposal>()
            .FromSql($"SELECT * FROM rule_proposals WHERE id = {ruleId} AND group_id = {groupId} FOR UPDATE")
            .AsNoTracking()
            .ToListAsync(ct);
        return rows.SingleOrDefault();
    }

    public Task<bool> HasVotedAsync(Guid ruleId, Guid userId, CancellationToken ct) =>
        db.Set<RuleVote>().AnyAsync(v => v.RuleId == ruleId && v.UserId == userId, ct);

    public async Task<bool> AddVoteAsync(RuleVote vote, CancellationToken ct)
    {
        db.Add(vote);
        try
        {
            await db.SaveChangesAsync(ct);
            return true;
        }
        catch (DbUpdateException ex) when (ex.InnerException is PostgresException
        {
            SqlState: PostgresErrorCodes.UniqueViolation,
            ConstraintName: RulesDbNames.VotesPrimaryKey,
        })
        {
            db.Entry(vote).State = EntityState.Detached;
            return false;
        }
    }

    public async Task<(int Yes, int No)> CountVotesAsync(Guid ruleId, CancellationToken ct)
    {
        var votes = db.Set<RuleVote>().Where(v => v.RuleId == ruleId);
        return (await votes.CountAsync(v => v.Approve, ct), await votes.CountAsync(v => !v.Approve, ct));
    }

    public Task<int> CountMembersAsync(Guid groupId, CancellationToken ct) =>
        db.Set<GroupMembership>().CountAsync(m => m.GroupId == groupId, ct);

    public Task DecideAsync(Guid ruleId, RuleStatus status, DateTimeOffset now, CancellationToken ct) =>
        db.Set<RuleProposal>().Where(r => r.Id == ruleId)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(r => r.Status, status)
                .SetProperty(r => r.DecidedAt, now), ct);

    private async Task<List<RuleRow>> LoadAsync(IQueryable<RuleProposal> proposals, CancellationToken ct)
    {
        var rows = await (
            from rule in proposals.AsNoTracking()
            join user in db.Set<AppUser>() on rule.ProposedByUserId equals user.Id
            select new { rule, proposer = new RuleUser(user.Id, user.DisplayName) })
            .ToListAsync(ct);
        var ids = rows.Select(r => r.rule.Id).ToList();
        var votes = await (
            from vote in db.Set<RuleVote>().AsNoTracking()
            join user in db.Set<AppUser>() on vote.UserId equals user.Id
            where ids.Contains(vote.RuleId)
            select new { vote.RuleId, response = new RuleVoteResponse(new RuleUser(user.Id, user.DisplayName), vote.Approve, vote.VotedAt) })
            .ToListAsync(ct);
        var byRule = votes.ToLookup(v => v.RuleId, v => v.response);

        return rows
            .Select(r => new RuleRow(r.rule, r.proposer, byRule[r.rule.Id].OrderBy(v => v.VotedAt).ToList()))
            .ToList();
    }
}
