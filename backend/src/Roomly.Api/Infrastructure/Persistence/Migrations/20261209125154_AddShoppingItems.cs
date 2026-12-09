using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Roomly.Api.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddShoppingItems : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "shopping_items",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    group_id = table.Column<Guid>(type: "uuid", nullable: false),
                    name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    quantity = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: true),
                    added_by_user_id = table.Column<Guid>(type: "uuid", nullable: false),
                    added_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    bought_by_user_id = table.Column<Guid>(type: "uuid", nullable: true),
                    bought_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_shopping_items", x => x.id);
                    table.CheckConstraint("ck_shopping_items_bought_pair", "(bought_by_user_id IS NULL) = (bought_at IS NULL)");
                    table.ForeignKey(
                        name: "fk_shopping_items_asp_net_users_added_by_user_id",
                        column: x => x.added_by_user_id,
                        principalTable: "asp_net_users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_shopping_items_asp_net_users_bought_by_user_id",
                        column: x => x.bought_by_user_id,
                        principalTable: "asp_net_users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_shopping_items_groups_group_id",
                        column: x => x.group_id,
                        principalTable: "groups",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "ix_shopping_items_added_by_user_id",
                table: "shopping_items",
                column: "added_by_user_id");

            migrationBuilder.CreateIndex(
                name: "ix_shopping_items_bought_by_user_id",
                table: "shopping_items",
                column: "bought_by_user_id");

            migrationBuilder.CreateIndex(
                name: "ix_shopping_items_group_id_added_at",
                table: "shopping_items",
                columns: new[] { "group_id", "added_at" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "shopping_items");
        }
    }
}
