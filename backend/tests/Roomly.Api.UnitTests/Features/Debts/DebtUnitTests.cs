using FluentAssertions;
using Moq;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Debts;
using Roomly.Api.Features.Debts.Dtos;
using Roomly.Api.Features.Debts.Validators;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.UnitTests.Features.Debts;

public sealed class DebtUnitTests
{
    private static readonly Guid GroupId = Guid.NewGuid();
    private static readonly DebtPerson Me = new(Guid.NewGuid(), "Ben");
    private static readonly DebtPerson Ece = new(Guid.NewGuid(), "Ece");
    private static readonly DebtPerson Ali = new(Guid.NewGuid(), "Ali");
    private static readonly DateTimeOffset Now = new(2026, 12, 9, 10, 0, 0, TimeSpan.Zero);

    private readonly Mock<ISpaceRepository> _spaces = new();
    private readonly Mock<IDebtRepository> _debts = new();
    private readonly Mock<IClock> _clock = new();

    [Theory]
    [InlineData(100.0, "Market", true)]
    [InlineData(0.01, "M", true)]
    [InlineData(999999.99, "Market", true)]
    [InlineData(0.0, "Market", false)]
    [InlineData(-5.0, "Market", false)]
    [InlineData(1000000.0, "Market", false)]
    [InlineData(1.005, "Market", false)]
    [InlineData(100.0, "   ", false)]
    [InlineData(100.0, null, false)]
    public void AddValidator_ChecksAmountAndDescription_DEBT03(double amount, string? description, bool valid)
    {
        var request = new AddDebtRequest(Me.Id, Ece.Id, (decimal)amount, description);

        new AddDebtValidator().Validate(request).IsValid.Should().Be(valid);
    }

    [Fact]
    public void AddValidator_ChecksParties_DEBT03()
    {
        var validator = new AddDebtValidator();

        validator.Validate(new AddDebtRequest(null, Ece.Id, 10m, "Market")).IsValid.Should().BeFalse();
        validator.Validate(new AddDebtRequest(Me.Id, null, 10m, "Market")).IsValid.Should().BeFalse();
        validator.Validate(new AddDebtRequest(Me.Id, Me.Id, 10m, "Market")).IsValid.Should().BeFalse();
        validator.Validate(new AddDebtRequest(Me.Id, Ece.Id, 10m, new string('a', 101))).IsValid.Should().BeFalse();
        validator.Validate(new AddDebtRequest(Me.Id, Ece.Id, 10m, new string('a', 100))).IsValid.Should().BeTrue();
    }

    [Theory]
    [InlineData(false, false, DebtStatus.Open)]
    [InlineData(true, false, DebtStatus.PendingConfirmation)]
    [InlineData(false, true, DebtStatus.Settled)]
    [InlineData(true, true, DebtStatus.Settled)]
    public void StatusOf_DerivesFromTimestamps_DEBT01(bool requested, bool settled, DebtStatus expected)
    {
        DebtRules.StatusOf(requested ? Now : null, settled ? Now : null).Should().Be(expected);
    }

    [Fact]
    public void Decorate_GivesDebtorAndCreditorOnlyTheirOwnActions_DEBT04_DEBT05_DEBT06()
    {
        var open = Response(debtor: Me, creditor: Ece);
        var pending = Response(debtor: Me, creditor: Ece, requestedAt: Now);

        var openForDebtor = DebtRules.Decorate(open, Me.Id, MembershipRole.Member);
        var openForCreditor = DebtRules.Decorate(open, Ece.Id, MembershipRole.Member);
        var pendingForDebtor = DebtRules.Decorate(pending, Me.Id, MembershipRole.Member);
        var pendingForCreditor = DebtRules.Decorate(pending, Ece.Id, MembershipRole.Member);

        openForDebtor.CanRequestSettlement.Should().BeTrue();
        openForDebtor.CanConfirm.Should().BeFalse();
        openForCreditor.CanConfirm.Should().BeTrue("elden ödemede alacaklı doğrudan kapatabilir");
        openForCreditor.CanReject.Should().BeFalse();
        pendingForDebtor.CanRequestSettlement.Should().BeFalse("bildirim zaten yapıldı");
        pendingForCreditor.CanConfirm.Should().BeTrue();
        pendingForCreditor.CanReject.Should().BeTrue();
    }

    [Fact]
    public void Decorate_SettledDebtHasNoActions_DEBT07()
    {
        var settled = Response(debtor: Me, creditor: Ece, requestedAt: Now, settledAt: Now);

        var forAdmin = DebtRules.Decorate(settled, Ali.Id, MembershipRole.Admin);
        var forCreditor = DebtRules.Decorate(settled, Ece.Id, MembershipRole.Member);

        forAdmin.Status.Should().Be(DebtStatus.Settled);
        forAdmin.CanDelete.Should().BeFalse();
        forCreditor.CanConfirm.Should().BeFalse();
        forCreditor.CanReject.Should().BeFalse();
    }

    [Theory]
    [InlineData(true, false, true)]
    [InlineData(false, false, false)]
    [InlineData(false, true, true)]
    public void CanDelete_OnlyCreatorOrAdmin_DEBT07(bool isCreator, bool isAdmin, bool expected)
    {
        var debt = Response(debtor: Ece, creditor: Ali, createdBy: isCreator ? Me : Ece);

        DebtRules.CanDelete(debt, Me.Id, isAdmin ? MembershipRole.Admin : MembershipRole.Member)
            .Should().Be(expected);
    }

    [Fact]
    public void Balances_NetsOpenDebtsPerPersonAndIgnoresSettled_DEBT08()
    {
        var debts = new[]
        {
            Response(debtor: Ece, creditor: Me, amount: 150m),
            Response(debtor: Me, creditor: Ece, amount: 50m),
            Response(debtor: Me, creditor: Ali, amount: 75m),
            Response(debtor: Ece, creditor: Me, amount: 500m, settledAt: Now),
            Response(debtor: Ali, creditor: Ece, amount: 900m),
        };

        var balances = DebtRules.Balances(debts, Me.Id);

        balances.Should().HaveCount(2, "kapanmış borç ve taraf olmadığım borç sayılmaz");
        balances[0].Should().Be(new DebtBalance(Ece, 100m));
        balances[1].Should().Be(new DebtBalance(Ali, -75m));
    }

    [Fact]
    public void Balances_HidesPeopleWhoseDebtsCancelOut_DEBT08()
    {
        var debts = new[]
        {
            Response(debtor: Ece, creditor: Me, amount: 120.50m),
            Response(debtor: Me, creditor: Ece, amount: 120.50m),
        };

        DebtRules.Balances(debts, Me.Id).Should().BeEmpty();
    }

    [Fact]
    public async Task EveryOperation_WhenNotMember_ReturnsSpaceNotFoundWithoutTouchingDebts_DEBT09()
    {
        _spaces.Setup(s => s.GetRoleAsync(GroupId, Me.Id, It.IsAny<CancellationToken>()))
            .ReturnsAsync((MembershipRole?)null);
        var service = CreateService();
        var debtId = Guid.NewGuid();
        var request = new AddDebtRequest(Me.Id, Ece.Id, 100m, "Market");

        (await service.ListAsync(GroupId, Me.Id, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.AddAsync(GroupId, Me.Id, request, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.RequestSettlementAsync(GroupId, debtId, Me.Id, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.ConfirmAsync(GroupId, debtId, Me.Id, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.RejectAsync(GroupId, debtId, Me.Id, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.DeleteAsync(GroupId, debtId, Me.Id, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        _debts.VerifyNoOtherCalls();
    }

    [Fact]
    public async Task Add_WhenRequesterIsNotPartyOrPartyIsNotMember_IsRejected_DEBT02()
    {
        IsMember(Me.Id, MembershipRole.Member);
        IsMember(Ece.Id, MembershipRole.Member);
        _spaces.Setup(s => s.GetRoleAsync(GroupId, Ali.Id, It.IsAny<CancellationToken>()))
            .ReturnsAsync((MembershipRole?)null);
        var service = CreateService();

        var notParty = await service.AddAsync(GroupId, Me.Id, new AddDebtRequest(Ece.Id, Ali.Id, 10m, "Market"), default);
        var notMember = await service.AddAsync(GroupId, Me.Id, new AddDebtRequest(Me.Id, Ali.Id, 10m, "Market"), default);

        notParty.Error.Should().Be(DebtErrors.Forbidden);
        notMember.Error.Should().Be(DebtErrors.PartyNotMember);
        _debts.Verify(d => d.AddAsync(It.IsAny<Debt>(), It.IsAny<CancellationToken>()), Times.Never);
    }

    [Fact]
    public async Task Add_TrimsDescriptionAndUsesClock_DEBT02()
    {
        Debt? saved = null;
        _clock.Setup(c => c.UtcNow).Returns(Now);
        IsMember(Me.Id, MembershipRole.Member);
        IsMember(Ece.Id, MembershipRole.Member);
        _debts.Setup(d => d.AddAsync(It.IsAny<Debt>(), It.IsAny<CancellationToken>()))
            .Callback<Debt, CancellationToken>((debt, _) => saved = debt)
            .Returns(Task.CompletedTask);
        _debts.Setup(d => d.FindAsync(GroupId, It.IsAny<Guid>(), It.IsAny<CancellationToken>()))
            .ReturnsAsync(() => Response(debtor: Ece, creditor: Me, createdBy: Me, id: saved!.Id));

        var result = await CreateService()
            .AddAsync(GroupId, Me.Id, new AddDebtRequest(Ece.Id, Me.Id, 150m, "  Market  "), default);

        result.IsSuccess.Should().BeTrue();
        result.Value.Status.Should().Be(DebtStatus.Open);
        result.Value.CanDelete.Should().BeTrue();
        saved!.Description.Should().Be("Market");
        saved.DebtorUserId.Should().Be(Ece.Id);
        saved.CreditorUserId.Should().Be(Me.Id);
        saved.CreatedByUserId.Should().Be(Me.Id);
        saved.CreatedAt.Should().Be(Now);
    }

    [Fact]
    public async Task Transitions_CheckPartyAndStatusBeforeWriting_DEBT04_DEBT06_DEBT07()
    {
        var open = Response(debtor: Ece, creditor: Me, createdBy: Ece);
        var settled = Response(debtor: Ece, creditor: Me, createdBy: Me, requestedAt: Now, settledAt: Now);
        IsMember(Me.Id, MembershipRole.Member);
        _debts.Setup(d => d.FindAsync(GroupId, open.Id, It.IsAny<CancellationToken>())).ReturnsAsync(open);
        _debts.Setup(d => d.FindAsync(GroupId, settled.Id, It.IsAny<CancellationToken>())).ReturnsAsync(settled);
        var service = CreateService();

        (await service.RequestSettlementAsync(GroupId, open.Id, Me.Id, default)).Error
            .Should().Be(DebtErrors.Forbidden, "ödeme bildirimini yalnızca borçlu yapar");
        (await service.RejectAsync(GroupId, open.Id, Me.Id, default)).Error
            .Should().Be(DebtErrors.NotPending);
        (await service.RequestSettlementAsync(GroupId, settled.Id, Me.Id, default)).Error
            .Should().Be(DebtErrors.Forbidden);
        (await service.DeleteAsync(GroupId, settled.Id, Me.Id, default)).Error
            .Should().Be(DebtErrors.AlreadySettled);
        (await service.DeleteAsync(GroupId, open.Id, Me.Id, default)).Error
            .Should().Be(DebtErrors.Forbidden, "kaydı açan Ece, istek sahibi üye Ben");
        _debts.Verify(d => d.RequestSettlementAsync(
            It.IsAny<Guid>(), It.IsAny<Guid>(), It.IsAny<DateTimeOffset>(), It.IsAny<CancellationToken>()), Times.Never);
        _debts.Verify(d => d.DeleteAsync(
            It.IsAny<Guid>(), It.IsAny<Guid>(), It.IsAny<CancellationToken>()), Times.Never);
    }

    private void IsMember(Guid userId, MembershipRole role) =>
        _spaces.Setup(s => s.GetRoleAsync(GroupId, userId, It.IsAny<CancellationToken>())).ReturnsAsync(role);

    private DebtService CreateService() => new(_spaces.Object, _debts.Object, _clock.Object);

    private static DebtResponse Response(
        DebtPerson debtor,
        DebtPerson creditor,
        decimal amount = 100m,
        DebtPerson? createdBy = null,
        DateTimeOffset? requestedAt = null,
        DateTimeOffset? settledAt = null,
        Guid? id = null) => new(
        id ?? Guid.NewGuid(),
        amount,
        "Market",
        DebtRules.StatusOf(requestedAt, settledAt),
        debtor,
        creditor,
        createdBy ?? debtor,
        DateTimeOffset.UnixEpoch,
        requestedAt,
        settledAt,
        false,
        false,
        false,
        false);
}
