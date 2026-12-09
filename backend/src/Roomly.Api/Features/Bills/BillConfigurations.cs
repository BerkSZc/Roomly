using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Roomly.Api.Features.Auth;
using Roomly.Api.Features.Groups;

namespace Roomly.Api.Features.Bills;

internal sealed class BillConfiguration : IEntityTypeConfiguration<Bill>
{
    public void Configure(EntityTypeBuilder<Bill> builder)
    {
        builder.ToTable(BillsDbNames.BillsTable, t =>
        {
            t.HasCheckConstraint(BillsDbNames.BillsDueDay,
                $"due_day BETWEEN {BillRules.DueDayMin} AND {BillRules.DueDayMax}");
            t.HasCheckConstraint(BillsDbNames.BillsAmountPositive, "amount_kurus IS NULL OR amount_kurus > 0");
        });

        builder.HasKey(b => b.Id);
        builder.Property(b => b.Name).HasMaxLength(Bill.NameMaxLength).IsRequired();
        builder.Property(b => b.Type).HasConversion<string>().HasMaxLength(10);

        // groups ve asp_net_users'a FK'ler Restrict (Groups README, Diğer modüller için).
        builder.HasOne<Group>().WithMany().HasForeignKey(b => b.GroupId).OnDelete(DeleteBehavior.Restrict)
            .HasConstraintName("fk_bills_groups_group_id");
        builder.HasOne<AppUser>().WithMany().HasForeignKey(b => b.CreatedByUserId).OnDelete(DeleteBehavior.Restrict);

        builder.HasIndex(b => b.GroupId, BillsDbNames.BillsGroupIdIndex)
            .HasDatabaseName(BillsDbNames.BillsGroupIdIndex);
    }
}

internal sealed class BillPeriodConfiguration : IEntityTypeConfiguration<BillPeriod>
{
    public void Configure(EntityTypeBuilder<BillPeriod> builder)
    {
        builder.ToTable(BillsDbNames.PeriodsTable, t => t.HasCheckConstraint(
            BillsDbNames.PeriodsAmountPositive, "amount_kurus IS NULL OR amount_kurus > 0"));

        builder.HasKey(p => p.Id);
        builder.Ignore(p => p.IsLocked);
        builder.HasOne(p => p.Bill).WithMany().HasForeignKey(p => p.BillId).OnDelete(DeleteBehavior.Restrict);
        builder.HasMany(p => p.Payments).WithOne().HasForeignKey(p => p.PeriodId).OnDelete(DeleteBehavior.Cascade);

        builder.HasIndex(p => new { p.BillId, p.Period }, BillsDbNames.PeriodsBillIdPeriodUnique)
            .IsUnique()
            .HasDatabaseName(BillsDbNames.PeriodsBillIdPeriodUnique);
    }
}

internal sealed class BillPaymentConfiguration : IEntityTypeConfiguration<BillPayment>
{
    public void Configure(EntityTypeBuilder<BillPayment> builder)
    {
        builder.ToTable(BillsDbNames.PaymentsTable, t => t.HasCheckConstraint(
            BillsDbNames.PaymentsPaidPair, "(paid_at IS NULL) = (marked_by_user_id IS NULL)"));

        builder.HasKey(p => new { p.PeriodId, p.UserId });
        builder.HasOne<AppUser>().WithMany().HasForeignKey(p => p.UserId).OnDelete(DeleteBehavior.Restrict);
        builder.HasOne<AppUser>().WithMany().HasForeignKey(p => p.MarkedByUserId).OnDelete(DeleteBehavior.Restrict);
    }
}
