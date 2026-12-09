using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Roomly.Api.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddBills : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "bills",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    group_id = table.Column<Guid>(type: "uuid", nullable: false),
                    name = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: false),
                    type = table.Column<string>(type: "character varying(10)", maxLength: 10, nullable: false),
                    amount_kurus = table.Column<long>(type: "bigint", nullable: true),
                    due_day = table.Column<int>(type: "integer", nullable: false),
                    first_period = table.Column<DateOnly>(type: "date", nullable: false),
                    created_by_user_id = table.Column<Guid>(type: "uuid", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    archived_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_bills", x => x.id);
                    table.CheckConstraint("ck_bills_amount_positive", "amount_kurus IS NULL OR amount_kurus > 0");
                    table.CheckConstraint("ck_bills_due_day", "due_day BETWEEN 1 AND 28");
                    table.ForeignKey(
                        name: "fk_bills_asp_net_users_created_by_user_id",
                        column: x => x.created_by_user_id,
                        principalTable: "asp_net_users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_bills_groups_group_id",
                        column: x => x.group_id,
                        principalTable: "groups",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "bill_periods",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    bill_id = table.Column<Guid>(type: "uuid", nullable: false),
                    period = table.Column<DateOnly>(type: "date", nullable: false),
                    due_date = table.Column<DateOnly>(type: "date", nullable: false),
                    amount_kurus = table.Column<long>(type: "bigint", nullable: true),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_bill_periods", x => x.id);
                    table.CheckConstraint("ck_bill_periods_amount_positive", "amount_kurus IS NULL OR amount_kurus > 0");
                    table.ForeignKey(
                        name: "fk_bill_periods_bills_bill_id",
                        column: x => x.bill_id,
                        principalTable: "bills",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "bill_payments",
                columns: table => new
                {
                    period_id = table.Column<Guid>(type: "uuid", nullable: false),
                    user_id = table.Column<Guid>(type: "uuid", nullable: false),
                    position = table.Column<int>(type: "integer", nullable: false),
                    share_kurus = table.Column<long>(type: "bigint", nullable: true),
                    paid_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    marked_by_user_id = table.Column<Guid>(type: "uuid", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_bill_payments", x => new { x.period_id, x.user_id });
                    table.CheckConstraint("ck_bill_payments_paid_pair", "(paid_at IS NULL) = (marked_by_user_id IS NULL)");
                    table.ForeignKey(
                        name: "fk_bill_payments_asp_net_users_marked_by_user_id",
                        column: x => x.marked_by_user_id,
                        principalTable: "asp_net_users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_bill_payments_asp_net_users_user_id",
                        column: x => x.user_id,
                        principalTable: "asp_net_users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_bill_payments_bill_periods_period_id",
                        column: x => x.period_id,
                        principalTable: "bill_periods",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "ix_bill_payments_marked_by_user_id",
                table: "bill_payments",
                column: "marked_by_user_id");

            migrationBuilder.CreateIndex(
                name: "ix_bill_payments_user_id",
                table: "bill_payments",
                column: "user_id");

            migrationBuilder.CreateIndex(
                name: "ux_bill_periods_bill_id_period",
                table: "bill_periods",
                columns: new[] { "bill_id", "period" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_bills_created_by_user_id",
                table: "bills",
                column: "created_by_user_id");

            migrationBuilder.CreateIndex(
                name: "ix_bills_group_id",
                table: "bills",
                column: "group_id");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "bill_payments");

            migrationBuilder.DropTable(
                name: "bill_periods");

            migrationBuilder.DropTable(
                name: "bills");
        }
    }
}
