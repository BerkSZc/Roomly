using FluentAssertions;
using Roomly.Api.Features.Expenses;
using Roomly.Api.Features.Expenses.Dtos;
using Roomly.Api.Features.Expenses.Validators;

namespace Roomly.Api.UnitTests.Features.Expenses;

public sealed class ExpenseSplitRulesTests
{
    private static readonly Guid Payer = Guid.Parse("00000000-0000-0000-0000-00000000000a");
    private static readonly Guid Ali = Guid.Parse("00000000-0000-0000-0000-00000000000b");
    private static readonly Guid Ece = Guid.Parse("00000000-0000-0000-0000-00000000000c");

    private static ShareInput S(Guid id, long amount, int? bp = null) => new(id, amount, bp);

    [Fact]
    public void Equal_GivesRemainderToPayer_EXP03()
    {
        ExpenseSplitRules.Equal(100, [Payer, Ali, Ece], Payer).Should().BeEquivalentTo(
            new Dictionary<Guid, long> { [Payer] = 34, [Ali] = 33, [Ece] = 33 });
        ExpenseSplitRules.Equal(100, [Ali, Payer, Ece], Payer)[Payer].Should().Be(34, "sıra değil ödeyen belirler");
    }

    [Fact]
    public void Equal_PayerNotParticipant_ShareIsOnlyRemainder_EXP03()
    {
        ExpenseSplitRules.Equal(101, [Ali, Ece], Payer).Should().BeEquivalentTo(
            new Dictionary<Guid, long> { [Ali] = 50, [Ece] = 50, [Payer] = 1 });
        ExpenseSplitRules.Equal(100, [Ali, Ece], Payer).Should().NotContainKey(Payer, "artık yoksa listede yer almaz");
    }

    [Fact]
    public void Percent_RoundsDownAndGivesRemainderToPayer_EXP03()
    {
        var shares = ExpenseSplitRules.Percent(1000, new Dictionary<Guid, int> { [Ali] = 3333, [Ece] = 6667 }, Payer);
        shares.Should().BeEquivalentTo(new Dictionary<Guid, long> { [Ali] = 333, [Ece] = 666, [Payer] = 1 });
        shares.Values.Sum().Should().Be(1000);
    }

    public static TheoryData<long, SplitType, ShareInput[]> ValidSplits => new()
    {
        { 100, SplitType.Equal, [S(Payer, 34), S(Ali, 33), S(Ece, 33)] },
        { 101, SplitType.Equal, [S(Ali, 50), S(Ece, 50), S(Payer, 1)] },
        { 100, SplitType.Equal, [S(Ali, 50), S(Ece, 50)] },
        { 1000, SplitType.Percent, [S(Ali, 333, 3333), S(Ece, 666, 6667), S(Payer, 1)] },
        { 1001, SplitType.Percent, [S(Payer, 501, 5000), S(Ali, 500, 5000)] },
        { 1000, SplitType.Amount, [S(Payer, 700), S(Ali, 300)] },
        { 1000, SplitType.Amount, [S(Ali, 1000), S(Ece, 0)] },
    };

    [Theory]
    [MemberData(nameof(ValidSplits))]
    public void Validate_AcceptsSplitsMatchingTheRules_EXP02_EXP03(long total, SplitType type, ShareInput[] shares) =>
        ExpenseSplitRules.Validate(total, type, Payer, shares).Should().BeNull();

    public static TheoryData<long, SplitType, ShareInput[], string> InvalidSplits => new()
    {
        { 0, SplitType.Equal, [S(Payer, 0)], "Tutar 0'dan büyük olmalı." },
        { 100, SplitType.Equal, [], "Bölüşüme en az bir kişi dahil et." },
        { 100, SplitType.Amount, [S(Ali, 50), S(Ali, 50)], "Bir kişi bölüşümde yalnızca bir kez yer alabilir." },
        { 100, SplitType.Amount, [S(Ali, 150), S(Ece, -50)], "Paylar negatif olamaz." },
        { 100, SplitType.Amount, [S(Ali, 60), S(Ece, 30)], "Tutarların toplamı gider tutarı olmalı." },
        { 100, SplitType.Equal, [S(Ali, 50, 5000), S(Ece, 50, 5000)], "Yüzde yalnızca yüzde bölüşümünde verilir." },
        { 100, SplitType.Equal, [S(Payer, 33), S(Ali, 34), S(Ece, 33)], "Paylar eşit bölünmemiş." },
        { 100, SplitType.Equal, [S(Payer, 10), S(Ali, 45), S(Ece, 45)], "Paylar eşit bölünmemiş." },
        { 1000, SplitType.Percent, [S(Ali, 500, 5000), S(Ece, 490, 4900), S(Payer, 10)], "Yüzdelerin toplamı 100 olmalı." },
        { 1000, SplitType.Percent, [S(Ali, 500, 5000), S(Ece, 500)], "Her kişinin yüzdesi girilmeli." },
        { 1000, SplitType.Percent, [S(Ali, 600, 5000), S(Ece, 400, 5000)], "Paylar yüzdelere göre hesaplanmamış." },
    };

    [Theory]
    [MemberData(nameof(InvalidSplits))]
    public void Validate_RejectsSplitsBreakingTheRules_EXP01_EXP02_EXP03(
        long total, SplitType type, ShareInput[] shares, string message) =>
        ExpenseSplitRules.Validate(total, type, Payer, shares).Should().Be(message);

    [Theory]
    [InlineData(0L, "amountKurus")]
    [InlineData(-5L, "amountKurus")]
    [InlineData(100_000_001L, "amountKurus")]
    [InlineData(null, "amountKurus")]
    public void Validator_RejectsNonPositiveOrTooLargeAmount_EXP01(long? amount, string field)
    {
        var result = new SaveExpenseValidator().Validate(Request(amount: amount));
        result.IsValid.Should().BeFalse();
        result.Errors.Select(e => e.PropertyName).Should().Contain(p => string.Equals(p, field, StringComparison.OrdinalIgnoreCase));
    }

    [Fact]
    public void Validator_ChecksDescriptionCategoryAndShares_EXP01()
    {
        var validator = new SaveExpenseValidator();
        validator.Validate(Request()).IsValid.Should().BeTrue();
        validator.Validate(Request(description: "   ")).IsValid.Should().BeFalse();
        validator.Validate(Request(description: new string('a', Expense.DescriptionMaxLength + 1))).IsValid.Should().BeFalse();
        validator.Validate(Request() with { Category = null }).IsValid.Should().BeFalse();
        validator.Validate(Request() with { Category = (ExpenseCategory)99 }).IsValid.Should().BeFalse();
        validator.Validate(Request() with { Shares = [] }).IsValid.Should().BeFalse();
        validator.Validate(Request() with { Shares = [new ExpenseShareRequest(Ali, 100, 10_001)] }).IsValid.Should().BeFalse();
    }

    private static SaveExpenseRequest Request(long? amount = 100, string description = "Market") =>
        new(description, ExpenseCategory.Market, amount, SplitType.Amount, [new ExpenseShareRequest(Ali, amount, null)]);
}
