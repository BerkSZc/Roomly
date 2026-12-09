using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Roomly.Api.Features.Auth;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Shopping;

internal sealed class ShoppingItemConfiguration : IEntityTypeConfiguration<ShoppingItem>
{
    public void Configure(EntityTypeBuilder<ShoppingItem> builder)
    {
        builder.ToTable(ShoppingDbNames.ItemsTable, t => t.HasCheckConstraint(
            ShoppingDbNames.ItemsBoughtPair,
            "(bought_by_user_id IS NULL) = (bought_at IS NULL)"));

        builder.HasKey(i => i.Id);
        builder.Property(i => i.Name).HasMaxLength(ShoppingItem.NameMaxLength).IsRequired();
        builder.Property(i => i.Quantity).HasMaxLength(ShoppingItem.QuantityMaxLength);

        // groups ve asp_net_users'a FK'ler Restrict (Groups README, Diğer modüller için).
        builder.HasOne<Group>()
            .WithMany()
            .HasForeignKey(i => i.GroupId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AppUser>()
            .WithMany()
            .HasForeignKey(i => i.AddedByUserId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne<AppUser>()
            .WithMany()
            .HasForeignKey(i => i.BoughtByUserId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasIndex(i => new { i.GroupId, i.AddedAt }, ShoppingDbNames.ItemsGroupIdAddedAtIndex)
            .HasDatabaseName(ShoppingDbNames.ItemsGroupIdAddedAtIndex);
    }
}
