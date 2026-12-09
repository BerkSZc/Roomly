using FluentAssertions;
using Moq;
using Roomly.Api.Common.Time;
using Roomly.Api.Features.Groups;
using Roomly.Api.Features.Shopping;
using Roomly.Api.Features.Shopping.Dtos;
using Roomly.Api.Features.Shopping.Validators;

namespace Roomly.Api.UnitTests.Features.Shopping;

public sealed class ShoppingUnitTests
{
    private static readonly Guid GroupId = Guid.NewGuid();
    private static readonly Guid UserId = Guid.NewGuid();
    private static readonly Guid OtherUserId = Guid.NewGuid();

    private readonly Mock<ISpaceRepository> _spaces = new();
    private readonly Mock<IShoppingRepository> _items = new();
    private readonly Mock<IClock> _clock = new();

    [Theory]
    [InlineData("Süt", null, true)]
    [InlineData("  Süt  ", "  2 litre ", true)]
    [InlineData("Süt", "", true)]
    [InlineData("", null, false)]
    [InlineData("   ", null, false)]
    [InlineData(null, null, false)]
    public void AddValidator_ChecksNameAndQuantity_SHOP03(string? name, string? quantity, bool valid)
    {
        new AddShoppingItemValidator().Validate(new AddShoppingItemRequest(name, quantity))
            .IsValid.Should().Be(valid);
    }

    [Theory]
    [InlineData(100, 50, true)]
    [InlineData(101, 0, false)]
    [InlineData(1, 51, false)]
    public void AddValidator_LengthBoundaries_SHOP03(int nameLength, int quantityLength, bool valid)
    {
        var request = new AddShoppingItemRequest(new string('a', nameLength), new string('b', quantityLength));

        new AddShoppingItemValidator().Validate(request).IsValid.Should().Be(valid);
    }

    [Theory]
    [InlineData(MembershipRole.Member, true, true)]
    [InlineData(MembershipRole.Member, false, false)]
    [InlineData(MembershipRole.Admin, false, true)]
    public void CanDelete_OnlyAdderOrAdmin_SHOP06(MembershipRole role, bool isAdder, bool expected)
    {
        ShoppingRules.CanDelete(UserId, role, isAdder ? UserId : OtherUserId).Should().Be(expected);
    }

    [Fact]
    public async Task EveryOperation_WhenNotMember_ReturnsSpaceNotFoundWithoutTouchingItems_SHOP07()
    {
        _spaces.Setup(s => s.GetRoleAsync(GroupId, UserId, It.IsAny<CancellationToken>()))
            .ReturnsAsync((MembershipRole?)null);
        var service = CreateService();
        var itemId = Guid.NewGuid();

        (await service.ListAsync(GroupId, UserId, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.AddAsync(GroupId, UserId, "Süt", null, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.MarkBoughtAsync(GroupId, itemId, UserId, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.UnmarkBoughtAsync(GroupId, itemId, UserId, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        (await service.DeleteAsync(GroupId, itemId, UserId, default)).Error.Should().Be(GroupErrors.SpaceNotFound);
        _items.VerifyNoOtherCalls();
    }

    [Fact]
    public async Task Delete_ByOtherMember_ReturnsForbiddenAndKeepsItem_SHOP06()
    {
        var item = Item(addedBy: OtherUserId);
        _spaces.Setup(s => s.GetRoleAsync(GroupId, UserId, It.IsAny<CancellationToken>()))
            .ReturnsAsync(MembershipRole.Member);
        _items.Setup(i => i.FindAsync(GroupId, item.Id, It.IsAny<CancellationToken>())).ReturnsAsync(item);

        var result = await CreateService().DeleteAsync(GroupId, item.Id, UserId, default);

        result.Error.Should().Be(ShoppingErrors.Forbidden);
        _items.Verify(i => i.DeleteAsync(It.IsAny<Guid>(), It.IsAny<Guid>(), It.IsAny<CancellationToken>()), Times.Never);
    }

    [Fact]
    public async Task Add_TrimsInputAndUsesClock_SHOP02()
    {
        var now = new DateTimeOffset(2026, 12, 9, 10, 0, 0, TimeSpan.Zero);
        ShoppingItem? saved = null;
        _clock.Setup(c => c.UtcNow).Returns(now);
        _spaces.Setup(s => s.GetRoleAsync(GroupId, UserId, It.IsAny<CancellationToken>()))
            .ReturnsAsync(MembershipRole.Member);
        _items.Setup(i => i.AddAsync(It.IsAny<ShoppingItem>(), It.IsAny<CancellationToken>()))
            .Callback<ShoppingItem, CancellationToken>((item, _) => saved = item)
            .Returns(Task.CompletedTask);
        _items.Setup(i => i.FindAsync(GroupId, It.IsAny<Guid>(), It.IsAny<CancellationToken>()))
            .ReturnsAsync(() => Item(UserId, saved!.Id));

        var result = await CreateService().AddAsync(GroupId, UserId, "  Süt ", "   ", default);

        result.IsSuccess.Should().BeTrue();
        result.Value.CanDelete.Should().BeTrue();
        saved!.Name.Should().Be("Süt");
        saved.Quantity.Should().BeNull();
        saved.AddedByUserId.Should().Be(UserId);
        saved.AddedAt.Should().Be(now);
    }

    private ShoppingService CreateService() => new(_spaces.Object, _items.Object, _clock.Object);

    private static ShoppingItemResponse Item(Guid addedBy, Guid? id = null) => new(
        id ?? Guid.NewGuid(), "Süt", null, new ShoppingUser(addedBy, "Ekleyen"), DateTimeOffset.UnixEpoch, null, null, false);
}
