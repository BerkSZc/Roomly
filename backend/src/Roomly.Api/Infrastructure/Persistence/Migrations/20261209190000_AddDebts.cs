using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Roomly.Api.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddDebts : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "debts",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    group_id = table.Column<Guid>(type: "uuid", nullable: false),
                    debtor_user_id = table.Column<Guid>(type: "uuid", nullable: false),
                    creditor_user_id = table.Column<Guid>(type: "uuid", nullable: false),
                    amount = table.Column<decimal>(type: "numeric(10,2)", precision: 10, scale: 2, nullable: false),
                    description = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    created_by_user_id = table.Column<Guid>(type: "uuid", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    settlement_requested_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    settled_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_debts", x => x.id);
                    table.CheckConstraint("ck_debts_amount_positive", "amount > 0");
                    table.CheckConstraint("ck_debts_parties_differ", "debtor_user_id <> creditor_user_id");
                    table.ForeignKey(
                        name: "fk_debts_asp_net_users_created_by_user_id",
                        column: x => x.created_by_user_id,
                        principalTable: "asp_net_users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_debts_asp_net_users_creditor_user_id",
                        column: x => x.creditor_user_id,
                        principalTable: "asp_net_users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_debts_asp_net_users_debtor_user_id",
                        column: x => x.debtor_user_id,
                        principalTable: "asp_net_users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_debts_groups_group_id",
                        column: x => x.group_id,
                        principalTable: "groups",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "ix_debts_created_by_user_id",
                table: "debts",
                column: "created_by_user_id");

            migrationBuilder.CreateIndex(
                name: "ix_debts_creditor_user_id",
                table: "debts",
                column: "creditor_user_id");

            migrationBuilder.CreateIndex(
                name: "ix_debts_debtor_user_id",
                table: "debts",
                column: "debtor_user_id");

            migrationBuilder.CreateIndex(
                name: "ix_debts_group_id_created_at",
                table: "debts",
                columns: new[] { "group_id", "created_at" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "debts");
        }
    }
}
