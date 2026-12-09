using System.Net;
using FluentAssertions;
using Microsoft.EntityFrameworkCore;
using Roomly.Api.Features.Bills;
using Roomly.Api.Features.Bills.Dtos;
using Roomly.Api.IntegrationTests.Infrastructure;
using static Roomly.Api.IntegrationTests.BillsFeature.BillsTestClient;

namespace Roomly.Api.IntegrationTests.BillsFeature;

/// <summary>UC6 uç noktaları (spec 0009). Saat 10 Aralık 2026, Türkiye saatiyle 12:00.</summary>
[Collection(PostgresCollection.Name)]
public sealed class BillsEndpointTests(PostgresFixture fixture) : IDisposable
{
    private readonly MutableClock _clock = new(new DateTimeOffset(2026, 12, 10, 9, 0, 0, TimeSpan.Zero));
    private BillsTestClient? _api;

    private BillsTestClient Api => _api ??= new BillsTestClient(fixture, _clock);

    public void Dispose() => _api?.Dispose();

    [Fact]
    public async Task AdminManagesBills_MembersOnlyRead_BILL01_BILL03()
    {
        var (admin, members, groupId) = await Api.CreateSpace();
        var member = members[0];

        var bill = await Api.CreateBill(admin, groupId, name: "  Ev kirası ", amountKurus: 1_500_000, dueDay: 5);
        bill.Name.Should().Be("Ev kirası");
        bill.PerPerson.Should().BeFalse();
        bill.FirstMonth.Should().Be("2027-01", "ayın 5'i geçti");

        var body = new { name = "Kira", type = "Kira", amountKurus = 100, dueDay = 5 };
        await Api.ShouldFail(member, HttpMethod.Post, Bills(groupId), HttpStatusCode.Forbidden, BillErrors.ForbiddenCode, body);
        await Api.ShouldFail(member, HttpMethod.Put, Bill(groupId, bill.Id), HttpStatusCode.Forbidden, BillErrors.ForbiddenCode, body);
        await Api.ShouldFail(member, HttpMethod.Delete, Bill(groupId, bill.Id), HttpStatusCode.Forbidden, BillErrors.ForbiddenCode);

        var updated = await Api.SendOk<BillResponse>(admin, HttpMethod.Put, Bill(groupId, bill.Id),
            new { name = "Kira", type = "Kira", amountKurus = 1_600_000, dueDay = 20 });
        updated.AmountKurus.Should().Be(1_600_000);

        var list = await Api.SendOk<List<BillResponse>>(member, HttpMethod.Get, Bills(groupId));
        list.Should().ContainSingle().Which.Should().Be(updated);

        using var delete = await Api.Send(admin, HttpMethod.Delete, Bill(groupId, bill.Id));
        delete.StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await Api.SendOk<List<BillResponse>>(member, HttpMethod.Get, Bills(groupId))).Should().BeEmpty();
    }

    [Theory]
    [InlineData(null, "Kira", 100L, 5, "name")]
    [InlineData("Kira", null, 100L, 5, "type")]
    [InlineData("Kira", "Kira", 0L, 5, "amountKurus")]
    [InlineData("Kira", "Kira", 100L, 29, "dueDay")]
    public async Task Create_WithInvalidInput_ReturnsValidationFailed_BILL01(
        string? name, string? type, long? amountKurus, int dueDay, string field)
    {
        var (admin, _, groupId) = await Api.CreateSpace();

        using var response = await Api.Send(admin, HttpMethod.Post, Bills(groupId), new { name, type, amountKurus, dueDay });

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.ErrorCodeAsync()).Should().Be("VALIDATION_FAILED");
        (await response.Content.ReadAsStringAsync()).Should().Contain($"\"{field}\"");
    }

    [Fact]
    public async Task TypeMustMatchSpaceType_EvRentAndUtilities_YurtAidat_BILL02()
    {
        var (evAdmin, _, evId) = await Api.CreateSpace("Ev");
        var (yurtAdmin, _, yurtId) = await Api.CreateSpace("Yurt");

        await Api.ShouldFail(evAdmin, HttpMethod.Post, Bills(evId), HttpStatusCode.BadRequest, BillErrors.TypeNotAllowedCode,
            new { name = "Aidat", type = "Aidat", amountKurus = 100, dueDay = 5 });
        await Api.ShouldFail(yurtAdmin, HttpMethod.Post, Bills(yurtId), HttpStatusCode.BadRequest, BillErrors.TypeNotAllowedCode,
            new { name = "Kira", type = "Kira", amountKurus = 100, dueDay = 5 });

        (await Api.CreateBill(evAdmin, evId, "Internet", name: "İnternet")).Type.Should().Be(BillType.Internet);
        (await Api.CreateBill(yurtAdmin, yurtId, "Aidat", name: "Yurt aidatı")).PerPerson.Should().BeTrue();
    }

    [Fact]
    public async Task CurrentMonthPeriod_OpensOnce_EvenConcurrently_AndSplitsAmongMembers_BILL04_BILL05()
    {
        var (admin, members, groupId) = await Api.CreateSpace(memberCount: 2);
        var bill = await Api.CreateBill(admin, groupId, amountKurus: 100_000, dueDay: 15);

        var lists = await Task.WhenAll(Enumerable.Range(0, 4).Select(i => Api.PeriodsOk(i % 2 == 0 ? admin : members[0], groupId)));

        lists.Should().AllSatisfy(l => l.Should().ContainSingle());
        lists.Select(l => l.Single().Id).Distinct().Should().ContainSingle("ay başına tek dönem");
        var period = lists[0].Single();
        period.Month.Should().Be("2026-12");
        period.DueDate.Should().Be(new DateOnly(2026, 12, 15));
        period.Bill.Id.Should().Be(bill.Id);
        period.Payments.Select(p => p.ShareKurus).Should().BeEquivalentTo(new long?[] { 33_334, 33_333, 33_333 });
        period.Payments.Select(p => p.User.Id).Should().BeEquivalentTo(members.Select(m => m.User.Id).Append(admin.User.Id));
        period.Payments.Should().AllSatisfy(p => p.Status.Should().Be(BillPaymentStatus.Pending));

        await using var db = fixture.CreateContext();
        (await db.Set<BillPeriod>().CountAsync(p => p.BillId == bill.Id)).Should().Be(1);
    }

    [Fact]
    public async Task BillAddedAfterDueDay_StartsNextMonth_AndPastMonthsAreNotBackfilled_BILL04()
    {
        var (admin, _, groupId) = await Api.CreateSpace();
        await Api.CreateBill(admin, groupId, dueDay: 5);

        (await Api.PeriodsOk(admin, groupId)).Should().BeEmpty();
        (await Api.PeriodsOk(admin, groupId, "2027-01")).Should().BeEmpty("gelecek ay açılmaz");

        _clock.UtcNow = new DateTimeOffset(2027, 1, 2, 9, 0, 0, TimeSpan.Zero);
        (await Api.PeriodsOk(admin, groupId)).Should().ContainSingle().Which.Month.Should().Be("2027-01");

        _clock.UtcNow = new DateTimeOffset(2027, 3, 2, 9, 0, 0, TimeSpan.Zero);
        (await Api.PeriodsOk(admin, groupId, "2027-02")).Should().BeEmpty("geçmiş ay için dönem açılmaz");
    }

    [Fact]
    public async Task YurtAidat_EveryoneOwesFullAmount_BILL05()
    {
        var (admin, _, groupId) = await Api.CreateSpace("Yurt", memberCount: 2);
        await Api.CreateBill(admin, groupId, "Aidat", amountKurus: 450_000, name: "Aidat");

        var period = (await Api.PeriodsOk(admin, groupId)).Single();

        period.Bill.PerPerson.Should().BeTrue();
        period.Payments.Should().HaveCount(3).And.AllSatisfy(p => p.ShareKurus.Should().Be(450_000));
    }

    [Fact]
    public async Task VariableBill_AmountEnteredByMember_ThenLockedAfterPayment_BILL06()
    {
        var (admin, members, groupId) = await Api.CreateSpace();
        var member = members[0];
        await Api.CreateBill(admin, groupId, "Elektrik", amountKurus: null, name: "Elektrik");
        var period = (await Api.PeriodsOk(member, groupId)).Single();
        period.AmountKurus.Should().BeNull();
        period.Payments.Should().AllSatisfy(p => p.ShareKurus.Should().BeNull());

        await Api.ShouldFail(member, HttpMethod.Put, Payment(groupId, period.Id, member.User.Id),
            HttpStatusCode.Conflict, BillErrors.AmountMissingCode);
        await Api.ShouldFail(member, HttpMethod.Put, Amount(groupId, period.Id),
            HttpStatusCode.BadRequest, "VALIDATION_FAILED", new { amountKurus = 0 });

        var withAmount = await Api.SendOk<BillPeriodResponse>(member, HttpMethod.Put, Amount(groupId, period.Id),
            new { amountKurus = 84_701 });
        withAmount.AmountKurus.Should().Be(84_701);
        withAmount.Payments.Select(p => p.ShareKurus).Should().BeEquivalentTo(new long?[] { 42_351, 42_350 });

        await Api.SendOk<BillPeriodResponse>(member, HttpMethod.Put, Payment(groupId, period.Id, member.User.Id));
        await Api.ShouldFail(admin, HttpMethod.Put, Amount(groupId, period.Id),
            HttpStatusCode.Conflict, BillErrors.PeriodLockedCode, new { amountKurus = 90_000 });
    }

    [Fact]
    public async Task Payments_OwnerOrAdminMarks_IdempotentAndUndoable_BILL07()
    {
        var (admin, members, groupId) = await Api.CreateSpace(memberCount: 2);
        var (ayse, mehmet) = (members[0], members[1]);
        await Api.CreateBill(admin, groupId);
        var period = (await Api.PeriodsOk(admin, groupId)).Single();

        var own = await Api.SendOk<BillPeriodResponse>(ayse, HttpMethod.Put, Payment(groupId, period.Id, ayse.User.Id));
        var mine = own.Payments.Single(p => p.User.Id == ayse.User.Id);
        mine.Status.Should().Be(BillPaymentStatus.Paid);
        mine.PaidAt.Should().Be(_clock.UtcNow);
        mine.MarkedBy!.Id.Should().Be(ayse.User.Id);
        mine.CanToggle.Should().BeTrue();
        own.Payments.Single(p => p.User.Id == mehmet.User.Id).CanToggle.Should().BeFalse();
        own.Locked.Should().BeTrue();

        _clock.UtcNow = _clock.UtcNow.AddHours(1);
        var again = await Api.SendOk<BillPeriodResponse>(ayse, HttpMethod.Put, Payment(groupId, period.Id, ayse.User.Id));
        again.Payments.Single(p => p.User.Id == ayse.User.Id).PaidAt.Should().Be(mine.PaidAt, "ilk işaret korunur");

        await Api.ShouldFail(ayse, HttpMethod.Put, Payment(groupId, period.Id, mehmet.User.Id),
            HttpStatusCode.Forbidden, BillErrors.ForbiddenCode);

        var byAdmin = await Api.SendOk<BillPeriodResponse>(admin, HttpMethod.Put, Payment(groupId, period.Id, mehmet.User.Id));
        byAdmin.Payments.Single(p => p.User.Id == mehmet.User.Id).MarkedBy!.Id.Should().Be(admin.User.Id);

        var undone = await Api.SendOk<BillPeriodResponse>(ayse, HttpMethod.Delete, Payment(groupId, period.Id, ayse.User.Id));
        var undoneAgain = await Api.SendOk<BillPeriodResponse>(ayse, HttpMethod.Delete, Payment(groupId, period.Id, ayse.User.Id));
        undone.Payments.Single(p => p.User.Id == ayse.User.Id).Status.Should().Be(BillPaymentStatus.Pending);
        undoneAgain.Should().BeEquivalentTo(undone);

        var stranger = await Api.Register("Yabancı");
        await Api.ShouldFail(admin, HttpMethod.Put, Payment(groupId, period.Id, stranger.User.Id),
            HttpStatusCode.NotFound, BillErrors.PaymentNotFoundCode);
    }

    [Fact]
    public async Task Status_BecomesOverdueAfterDueDateInTurkeyTime_BILL08()
    {
        var (admin, members, groupId) = await Api.CreateSpace();
        await Api.CreateBill(admin, groupId, dueDay: 15);
        var period = (await Api.PeriodsOk(admin, groupId)).Single();
        await Api.SendOk<BillPeriodResponse>(admin, HttpMethod.Put, Payment(groupId, period.Id, admin.User.Id));

        _clock.UtcNow = new DateTimeOffset(2026, 12, 15, 20, 59, 0, TimeSpan.Zero);
        var lastDay = (await Api.PeriodsOk(admin, groupId)).Single().Payments;
        lastDay.Single(p => p.User.Id == members[0].User.Id).Status.Should().Be(BillPaymentStatus.Pending);

        _clock.UtcNow = new DateTimeOffset(2026, 12, 15, 21, 0, 0, TimeSpan.Zero);
        var nextDay = (await Api.PeriodsOk(admin, groupId)).Single().Payments;
        nextDay.Single(p => p.User.Id == members[0].User.Id).Status.Should().Be(BillPaymentStatus.Overdue);
        nextDay.Single(p => p.User.Id == admin.User.Id).Status.Should().Be(BillPaymentStatus.Paid);

        await Api.ShouldFail(admin, HttpMethod.Get, Periods(groupId, "2026-13"), HttpStatusCode.BadRequest, "VALIDATION_FAILED");
    }

    [Fact]
    public async Task EditAndDelete_TouchOnlyUnpaidCurrentPeriod_AndKeepHistory_BILL09()
    {
        var (admin, members, groupId) = await Api.CreateSpace();
        var rent = await Api.CreateBill(admin, groupId, amountKurus: 100_000, dueDay: 15);
        var water = await Api.CreateBill(admin, groupId, "Su", amountKurus: 20_000, dueDay: 20, name: "Su");
        var periods = await Api.PeriodsOk(admin, groupId);
        var rentPeriod = periods.Single(p => p.Bill.Id == rent.Id);

        await Api.SendOk<BillResponse>(admin, HttpMethod.Put, Bill(groupId, water.Id),
            new { name = "Su faturası", type = "Su", amountKurus = 30_000, dueDay = 25 });
        var waterPeriod = (await Api.PeriodsOk(admin, groupId)).Single(p => p.Bill.Id == water.Id);
        waterPeriod.AmountKurus.Should().Be(30_000);
        waterPeriod.DueDate.Should().Be(new DateOnly(2026, 12, 25));
        waterPeriod.Payments.Select(p => p.ShareKurus).Should().AllBeEquivalentTo(15_000L);

        await Api.SendOk<BillPeriodResponse>(members[0], HttpMethod.Put, Payment(groupId, rentPeriod.Id, members[0].User.Id));
        await Api.SendOk<BillResponse>(admin, HttpMethod.Put, Bill(groupId, rent.Id),
            new { name = "Kira", type = "Kira", amountKurus = 200_000, dueDay = 15 });
        (await Api.PeriodsOk(admin, groupId)).Single(p => p.Bill.Id == rent.Id).AmountKurus.Should().Be(100_000, "ödenmiş dönem değişmez");

        foreach (var bill in new[] { rent, water })
        {
            using var delete = await Api.Send(admin, HttpMethod.Delete, Bill(groupId, bill.Id));
            delete.StatusCode.Should().Be(HttpStatusCode.NoContent);
        }

        (await Api.PeriodsOk(admin, groupId)).Select(p => p.Bill.Id).Should().Equal(rent.Id);
        _clock.UtcNow = new DateTimeOffset(2027, 1, 2, 9, 0, 0, TimeSpan.Zero);
        (await Api.PeriodsOk(admin, groupId)).Should().BeEmpty("arşivlenen tanım için yeni dönem açılmaz");
        await Api.ShouldFail(admin, HttpMethod.Delete, Bill(groupId, rent.Id), HttpStatusCode.NotFound, BillErrors.BillNotFoundCode);
    }

    [Fact]
    public async Task OutsidersAndOtherSpaces_AreHidden_AndAnonymousIsUnauthorized_BILL10()
    {
        var (admin, _, groupId) = await Api.CreateSpace();
        var (otherAdmin, _, otherGroupId) = await Api.CreateSpace();
        var bill = await Api.CreateBill(admin, groupId);
        var otherBill = await Api.CreateBill(otherAdmin, otherGroupId);
        var period = (await Api.PeriodsOk(admin, groupId)).Single();
        var otherPeriod = (await Api.PeriodsOk(otherAdmin, otherGroupId)).Single();
        var outsider = await Api.Register("Yabancı");
        var body = new { name = "Kira", type = "Kira", amountKurus = 100, dueDay = 5 };

        foreach (var (method, path, payload) in new (HttpMethod, string, object?)[]
        {
            (HttpMethod.Get, Bills(groupId), null),
            (HttpMethod.Post, Bills(groupId), body),
            (HttpMethod.Put, Bill(groupId, bill.Id), body),
            (HttpMethod.Delete, Bill(groupId, bill.Id), null),
            (HttpMethod.Get, Periods(groupId), null),
            (HttpMethod.Put, Amount(groupId, period.Id), new { amountKurus = 100 }),
            (HttpMethod.Put, Payment(groupId, period.Id, outsider.User.Id), null),
            (HttpMethod.Delete, Payment(groupId, period.Id, outsider.User.Id), null),
        })
        {
            await Api.ShouldFail(outsider, method, path, HttpStatusCode.NotFound, "SPACE_NOT_FOUND", payload);
        }

        await Api.ShouldFail(admin, HttpMethod.Put, Bill(groupId, otherBill.Id), HttpStatusCode.NotFound, BillErrors.BillNotFoundCode, body);
        await Api.ShouldFail(admin, HttpMethod.Put, Payment(groupId, otherPeriod.Id, admin.User.Id),
            HttpStatusCode.NotFound, BillErrors.PeriodNotFoundCode);

        using var anonymous = await Api.Http.GetAsync(Periods(groupId));
        anonymous.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task PaidAtAndMarkedBy_MustBeSetTogether_BILL07()
    {
        var (admin, _, groupId) = await Api.CreateSpace();
        await Api.CreateBill(admin, groupId);
        var period = (await Api.PeriodsOk(admin, groupId)).Single();
        var stranger = await Api.Register("Yabancı");

        var error = await fixture.InsertRejectedAsync(new BillPayment
        {
            PeriodId = period.Id,
            UserId = stranger.User.Id,
            Position = 9,
            PaidAt = _clock.UtcNow,
        });

        error.ShouldViolate(DbAssert.CheckViolation, BillsDbNames.PaymentsPaidPair);
    }
}
