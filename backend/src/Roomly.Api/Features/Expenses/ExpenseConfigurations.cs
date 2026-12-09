using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Roomly.Api.Features.Auth;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Expenses;

internal sealed class ExpenseConfiguration : IEntityTypeConfiguration<Expense>
{
    public void Configure(EntityTypeBuilder<Expense> builder)
    {
        builder.ToTable(ExpensesDbNames.ExpensesTable, t => t.HasCheckConstraint(
            ExpensesDbNames.ExpensesAmountPositive, "amount_kurus > 0"));

        builder.HasKey(e => e.Id);
        builder.Property(e => e.Description).HasMaxLength(Expense.DescriptionMaxLength).IsRequired();
        builder.Property(e => e.Category).HasConversion<string>().HasMaxLength(20);
        builder.Property(e => e.SplitType).HasConversion<string>().HasMaxLength(10);

        // groups ve asp_net_users'a FK'ler Restrict (Groups README, Diğer modüller için).
        builder.HasOne<Group>().WithMany().HasForeignKey(e => e.GroupId).OnDelete(DeleteBehavior.Restrict)
            .HasConstraintName("fk_expenses_groups_group_id");
        builder.HasOne<AppUser>().WithMany().HasForeignKey(e => e.PaidByUserId).OnDelete(DeleteBehavior.Restrict);
        builder.HasMany(e => e.Shares).WithOne().HasForeignKey(s => s.ExpenseId).OnDelete(DeleteBehavior.Cascade);

        builder.HasIndex(e => new { e.GroupId, e.CreatedAt }, ExpensesDbNames.ExpensesGroupIdCreatedAtIndex)
            .HasDatabaseName(ExpensesDbNames.ExpensesGroupIdCreatedAtIndex);
    }
}

internal sealed class ExpenseShareConfiguration : IEntityTypeConfiguration<ExpenseShare>
{
    public void Configure(EntityTypeBuilder<ExpenseShare> builder)
    {
        builder.ToTable(ExpensesDbNames.SharesTable, t =>
        {
            t.HasCheckConstraint(ExpensesDbNames.SharesAmountNonNegative, "amount_kurus >= 0");
            t.HasCheckConstraint(ExpensesDbNames.SharesPercentRange,
                $"percent_bp IS NULL OR percent_bp BETWEEN 0 AND {ExpenseSplitRules.PercentTotalBp}");
        });

        builder.HasKey(s => new { s.ExpenseId, s.UserId });
        builder.HasOne<AppUser>().WithMany().HasForeignKey(s => s.UserId).OnDelete(DeleteBehavior.Restrict);
    }
}
