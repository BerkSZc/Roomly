using FluentAssertions;
using Roomly.Api.Features.Bills;
using Roomly.Api.Features.Bills.Dtos;
using Roomly.Api.Features.Bills.Validators;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.UnitTests.Features.Bills;

public sealed class BillRulesTests
{
    [Fact]
    public void AllowedTypes_EvHasRentAndUtilities_YurtOnlyAidat_BILL02()
    {
        BillRules.AllowedTypes(GroupType.Ev).Should().BeEquivalentTo(
            [BillType.Kira, BillType.Elektrik, BillType.Su, BillType.Dogalgaz, BillType.Internet, BillType.Diger]);
        BillRules.AllowedTypes(GroupType.Yurt).Should().Equal(BillType.Aidat);
        BillRules.IsAllowed(GroupType.Ev, BillType.Aidat).Should().BeFalse();
        BillRules.IsAllowed(GroupType.Yurt, BillType.Kira).Should().BeFalse();
    }

    [Theory]
    [InlineData(100_000, 3, new long[] { 33_334, 33_333, 33_333 })]
    [InlineData(100_002, 4, new long[] { 25_001, 25_001, 25_000, 25_000 })]
    [InlineData(90_000, 3, new long[] { 30_000, 30_000, 30_000 })]
    [InlineData(2, 3, new long[] { 1, 1, 0 })]
    public void Shares_SplitEquallyAndGiveRemainderToFirstMembers_BILL05(long amount, int count, long[] expected)
    {
        var shares = BillRules.Shares(amount, BillType.Kira, count);

        shares.Should().Equal(expected.Select(s => (long?)s));
        shares.Sum().Should().Be(amount);
    }

    [Fact]
    public void Shares_AidatIsPerPerson_AndMissingAmountGivesEmptyShares_BILL05_BILL06()
    {
        BillRules.Shares(500_000, BillType.Aidat, 3).Should().Equal(500_000L, 500_000L, 500_000L);
        BillRules.Shares(null, BillType.Elektrik, 2).Should().Equal(new long?[] { null, null });
        BillRules.Shares(100, BillType.Su, 0).Should().BeEmpty();
    }

    [Theory]
    [InlineData(10, 15, "2026-12-01")]
    [InlineData(15, 15, "2026-12-01")]
    [InlineData(16, 15, "2027-01-01")]
    public void FirstPeriod_StartsNextMonth_WhenDueDayAlreadyPassed_BILL04(int today, int dueDay, string expected)
    {
        BillRules.FirstPeriod(new DateOnly(2026, 12, today), dueDay).Should().Be(DateOnly.Parse(expected));
    }

    [Fact]
    public void Today_UsesTurkeyTime_BILL08()
    {
        BillRules.Today(new DateTimeOffset(2026, 12, 15, 20, 59, 59, TimeSpan.Zero)).Should().Be(new DateOnly(2026, 12, 15));
        BillRules.Today(new DateTimeOffset(2026, 12, 15, 21, 0, 0, TimeSpan.Zero)).Should().Be(new DateOnly(2026, 12, 16));
    }

    [Fact]
    public void Status_PaidThenOverdueAfterDueDate_BILL08()
    {
        var due = new DateOnly(2026, 12, 15);

        BillRules.Status(null, due, due).Should().Be(BillPaymentStatus.Pending);
        BillRules.Status(null, due, due.AddDays(1)).Should().Be(BillPaymentStatus.Overdue);
        BillRules.Status(DateTimeOffset.UnixEpoch, due, due.AddDays(10)).Should().Be(BillPaymentStatus.Paid);
    }

    [Fact]
    public void CanTogglePayment_OwnerOrAdmin_BILL07()
    {
        var me = Guid.NewGuid();
        var other = Guid.NewGuid();

        BillRules.CanTogglePayment(me, MembershipRole.Member, me).Should().BeTrue();
        BillRules.CanTogglePayment(me, MembershipRole.Member, other).Should().BeFalse();
        BillRules.CanTogglePayment(me, MembershipRole.Admin, other).Should().BeTrue();
    }

    [Theory]
    [InlineData("Kira", 1, 1L, true)]
    [InlineData("Kira", 28, 100_000_000L, true)]
    [InlineData("Elektrik", 5, null, true)]
    [InlineData("", 5, 100L, false)]
    [InlineData("Kira", 0, 100L, false)]
    [InlineData("Kira", 29, 100L, false)]
    [InlineData("Kira", 5, 0L, false)]
    [InlineData("Kira", 5, 100_000_001L, false)]
    public void SaveValidator_ChecksNameDueDayAndAmount_BILL01(string name, int dueDay, long? amount, bool valid)
    {
        new SaveBillValidator().Validate(new SaveBillRequest(name, BillType.Kira, amount, dueDay))
            .IsValid.Should().Be(valid);
    }

    [Fact]
    public void SaveValidator_RejectsLongNameAndMissingType_BILL01()
    {
        var validator = new SaveBillValidator();

        validator.Validate(new SaveBillRequest(new string('a', 51), BillType.Kira, null, 5)).IsValid.Should().BeFalse();
        validator.Validate(new SaveBillRequest("Kira", null, null, 5)).IsValid.Should().BeFalse();
        validator.Validate(new SaveBillRequest(new string('a', 50), BillType.Kira, null, 5)).IsValid.Should().BeTrue();
    }
}
