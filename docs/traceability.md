# Traceability

Her gereksinim kimliğini, onu tanımlayan spec'e ve onu doğrulayan testlere bağlar. Test adı kimlikle biter (`_DM04`, `_BND02`); bir testi bulmak için kimliği kodda arayın. Projenin gereksinim kimliği varsa (ör. `BND-02`) o kullanılır, yoksa spec'in AC'si spec önekiyle (`DM` = spec 0002).

## UC2 / UC10 · Yaşam alanı

| ID | Gereksinim | Testler |
|---|---|---|
| FR-02 | Kurucu yönetici olur, oturumu yeni grubu gösterir, eşzamanlı kurulum tek grup oluşturur | `SpaceEndpointTests.Create_ConcurrentRequests_ProduceOnlyOneGroup_FR02`, `Create_EnforcesCapacityAndAssignsFounder_BND02`, mobil `space_test.dart` |
| BND-02 | Alan kurarken Ev 2–20, Yurt 2–6 kişi ve kurucu kapasiteye dahil | `SpaceEndpointTests.Create_EnforcesCapacityAndAssignsFounder_BND02`, mobil `space_test.dart` |
| FR-10 | Üyelik sona erer ve son üyeyle alan arşivlenir; eşzamanlı katılım tutarlı kalır | `SpaceEndpointTests.Leave_ConcurrentJoin_PreservesMembershipAndArchiveConsistency_FR10`, `Leave_TransfersByJoinTimeThenUserId_AndArchivesLast_TRG02`, mobil `space_test.dart` |
| TRG-02 | Yöneticilik en eski üyeye geçer; eşit zamanda kullanıcı kimliği sıralamayı belirler | `SpaceEndpointTests.Leave_TransfersByJoinTimeThenUserId_AndArchivesLast_TRG02` |
| SEC-03 | Alan bilgisi ve ayrılma uç noktaları üye olmayana ve ayrılan üyeye 404 döner | `SpaceEndpointTests.Leave_TransfersByJoinTimeThenUserId_AndArchivesLast_TRG02` |

## UC4 · Gider ekleme ve bölüşme

Kurallar ve varsayımlar: `backend/src/Roomly.Api/Features/Expenses/README.md`.

| ID | Gereksinim | Testler |
|---|---|---|
| EXP-01 | Tutar 0'dan büyük (en fazla 1.000.000 TL); açıklama 1–120 karakter, kategori ve bölüşüm tipi zorunlu | `ExpenseSplitRulesTests.Validator_RejectsNonPositiveOrTooLargeAmount_EXP01`, `Validator_ChecksDescriptionCategoryAndShares_EXP01`, `ExpensesEndpointTests.Create_InvalidAmountOrDescription_ReturnsValidationFailed_EXP01`, mobil `expenses` testleri |
| EXP-02 | Yüzdelerin toplamı 100, tutarların toplamı gider tutarı; en az bir kişi, herkes alanın üyesi; aksi halde `INVALID_SPLIT` | `ExpenseSplitRulesTests.Validate_AcceptsSplitsMatchingTheRules_EXP02_EXP03`, `Validate_RejectsSplitsBreakingTheRules_EXP01_EXP02_EXP03`, `ExpensesEndpointTests.Create_SharesBreakingTheRules_ReturnInvalidSplit_EXP02`, `Members_ListsSpaceMembers_ForSplitSelection_EXP02`, mobil `expenses` testleri |
| EXP-03 | Kuruş artığı ödeyene yazılır; ödeyen bölüşümde yoksa payı yalnızca artıktır | `ExpenseSplitRulesTests.Equal_GivesRemainderToPayer_EXP03`, `Equal_PayerNotParticipant_ShareIsOnlyRemainder_EXP03`, `Percent_RoundsDownAndGivesRemainderToPayer_EXP03`, `ExpensesEndpointTests.Create_EqualSplit_GivesRemainderToPayer_AndListsNewestFirst_EXP03`, `Create_PercentSplit_PayerOutsideSplitGetsOnlyRemainder_EXP02_EXP03`, mobil `expenses` testleri |
| EXP-04 | Gideri yalnızca ekleyen kişi ya da yönetici düzenler veya siler (`EXPENSE_FORBIDDEN`) | `ExpensesEndpointTests.UpdateAndDelete_OnlyCreatorOrAdmin_EXP04`, mobil `expenses` testleri |
| SEC-03 | Gider ve üye listesi uçları üye olmayana 404 döner | `ExpensesEndpointTests.NonMember_GetsSpaceNotFound_SEC03` |

## UC6 · Kira, aidat ve fatura yönetimi (spec 0009)

Testler `backend/tests/Roomly.Api.IntegrationTests/Bills/`, `backend/tests/Roomly.Api.UnitTests/Features/Bills/` ve `mobile/test/features/bills/` altında.

| ID | Gereksinim | Testler |
|---|---|---|
| BILL-01 | Yönetici tanım ekler; ad, tür, tutar ve gün doğrulanır | `BillsEndpointTests.AdminManagesBills_MembersOnlyRead_BILL01_BILL03`, `Create_WithInvalidInput_ReturnsValidationFailed_BILL01`, `BillRulesTests.SaveValidator_*_BILL01` |
| BILL-02 | Ev kira ve faturalar, Yurt yalnızca aidat (FR-06 yapı tipi) | `BillsEndpointTests.TypeMustMatchSpaceType_EvRentAndUtilities_YurtAidat_BILL02`, `BillRulesTests.AllowedTypes_*_BILL02`, mobil `bills_test.dart` |
| BILL-03 | Tanım yönetimi yalnızca yöneticide, üye okur | `BillsEndpointTests.AdminManagesBills_MembersOnlyRead_BILL01_BILL03`, mobil `bills_test.dart` |
| BILL-04 | Bulunulan ayın dönemi bir kez ve o anki üyelerle açılır | `BillsEndpointTests.CurrentMonthPeriod_OpensOnce_EvenConcurrently_AndSplitsAmongMembers_BILL04_BILL05`, `BillAddedAfterDueDay_StartsNextMonth_AndPastMonthsAreNotBackfilled_BILL04`, `BillRulesTests.FirstPeriod_*_BILL04` |
| BILL-05 | Eşit bölüşüm ve kuruş artığı; aidat kişi başı | `BillRulesTests.Shares_*_BILL05`, `BillsEndpointTests.YurtAidat_EveryoneOwesFullAmount_BILL05` |
| BILL-06 | Değişken tutarı üye girer; ödeme sonrası kilitlenir | `BillsEndpointTests.VariableBill_AmountEnteredByMember_ThenLockedAfterPayment_BILL06` |
| BILL-07 | Kişi bazlı ödeme: sahibi ya da yönetici işaretler, geri alır | `BillsEndpointTests.Payments_OwnerOrAdminMarks_IdempotentAndUndoable_BILL07`, `PaidAtAndMarkedBy_MustBeSetTogether_BILL07`, mobil `bills_test.dart` |
| BILL-08 | Durum Türkiye saatiyle `Pending` / `Overdue` / `Paid` | `BillsEndpointTests.Status_BecomesOverdueAfterDueDateInTurkeyTime_BILL08`, `BillRulesTests.Today_*_BILL08`, `Status_*_BILL08` |
| BILL-09 | Düzenleme ve silme yalnızca ödenmemiş bulunulan ayı etkiler, geçmiş kalır | `BillsEndpointTests.EditAndDelete_TouchOnlyUnpaidCurrentPeriod_AndKeepHistory_BILL09` |
| BILL-10 | Üye olmayana 404, başka alanın kaydı bulunamaz, oturumsuz 401 (SEC-03) | `BillsEndpointTests.OutsidersAndOtherSpaces_AreHidden_AndAnonymousIsUnauthorized_BILL10` |
| BILL-11 | Mobil faturalar ekranı, yönetim ekranı ve Ana Sayfa kartı | mobil `bills_test.dart` |

## Spec 0002 · Veri modeli

Entegrasyon testleri `backend/tests/Roomly.Api.IntegrationTests/DataModel/`, unit testler `backend/tests/Roomly.Api.UnitTests/Features/Groups/` altında.

| ID | Gereksinim | Spec | Testler |
|---|---|---|---|
| DM01 | `InitialDataModel` boş PostgreSQL 16'ya uygulanır, beklenen tablolar var, rol tabloları yok | [0002 AC-1](specs/0002-data-model/index.md) | `SchemaTests.Migrate_OnEmptyDatabase_CreatesExpectedSchema_DM01` |
| DM02 | Tüm tablo, sütun, index ve kısıt adları snake_case | 0002 AC-2 | `SchemaTests.Migrate_AllTableColumnIndexAndConstraintNames_AreSnakeCase_DM02` |
| DM03 | Aynı `(group_id, user_id)` ikinci kez yazılamaz | 0002 AC-3 | `MembershipConstraintTests.InsertMembership_WhenSamePairExists_IsRejected_DM03` |
| DM04 | Kullanıcı aynı anda iki grupta olamaz | 0002 AC-4 | `MembershipConstraintTests.InsertMembership_WhenUserInAnotherGroup_IsRejected_DM04` |
| DM05 | Grupta tek yönetici; rol yalnızca `Admin` ya da `Member` | 0002 AC-5 | `MembershipConstraintTests.*_DM05` (3 test) |
| BND-02 | Kapasite türe göre: `Ev` 2 ile 20, `Yurt` 2 ile 6, yönetici dahil | 0002 AC-6 | `GroupCapacityConstraintTests.*_BND02` (8 durum), `GroupCapacityRulesTests.*_BND02` (unit) |
| DM07 | Davet kodu yalnızca 32 baytlık SHA-256 özeti; normalizasyon | 0002 AC-7 | `InviteCodeHasherTests.*_DM07` (unit), `SchemaTests.InviteCodes_HaveNoPlainTextCodeColumn_DM07`, `InviteCodeConstraintTests.InsertInviteCode_WithHashNot32Bytes_IsRejected_DM07` |
| DM08 | Grupta tek iptal edilmemiş kod; `code_hash` benzersiz; önce iptal sonra ekleme sırası çalışır | 0002 AC-8 | `InviteCodeConstraintTests.*_DM08` (4 test) |
| DM09 | Refresh token özeti 32 bayt, `token_hash` ve `replaced_by_id` benzersiz, rotasyon zinciri | 0002 AC-9 | `RefreshTokenConstraintTests.*_DM09` (4 test) |
| DM10 | `display_name` zorunlu, en fazla 50; e-posta benzersiz; `deleted_at` boş olabilir | 0002 AC-10 | `UserConstraintTests.*_DM10` (5 test) |
| DM11 | Grup silinince üyelik ve kodlar silinir; üyeliği ya da kodu olan kullanıcı silinemez; `closed_at` boş olabilir | 0002 AC-11 | `DeleteBehaviorTests.*_DM11` (4 test) |
| DM12 | Entity'ler `DbSet` olmadan, `IEntityTypeConfiguration` ile kaydolur, `Set<T>()` ile erişilir | 0002 AC-12 | `SchemaTests.AppDbContext_DeclaresNoDbSets_ModulesRegisterThroughConfigurations_DM12`, `DataModelRoundTripTests.*_DM12` |
| DM13 | Zaman sütunları `timestamptz`, şemada varsayılan yok | 0002 AC-13 | `SchemaTests.Migrate_TimeColumns_AreTimestamptzWithoutDefaults_DM13`, `DataModelRoundTripTests.WriteTimestamps_RoundTripAsUtc_DM13` |
| DM14 | Her index ve kısıt, kodda sabit duran adla oluşur | 0002 AC-14 | `SchemaTests.Migrate_EveryNamedConstraintConstant_ExistsInDatabase_DM14`, tüm kısıt testleri `ConstraintName` kontrol eder |

## Spec 0003 · Tasarım sistemi

Widget testleri `mobile/test/core/design_system_test.dart` altında.

| ID | Gereksinim | Spec | Testler |
|---|---|---|---|
| DS-01 | Açık ve koyu tema seed `#1F2E23`'ten, marka rolleri (zemin, mürekkep, lime), Material 3 | [0003 AC-1](specs/0003-design-system.md) | `açık ve koyu tema seed ve marka renklerinden türetilir DS-01` |
| DS-02 | `AppSpacing` ve `AppRadius` değerleri | 0003 AC-2 | `boşluk ve köşe tokenları sabit değerlerdedir DS-02` |
| DS-03 | Düğme 48 dp, dolgulu alan, gölgesiz kart, floating snackbar | 0003 AC-3 | `düğme, alan ve kart temaları token kullanır DS-03` |
| DS-04 | Şifre alanı göster / gizle düğmesi ve etiketi | 0003 AC-4 | `şifre alanı göster düğmesiyle görünür olur DS-04`, `alan önek ikonu ve içte kalan etiketle çizilir DS-04` |
| DS-05 | Yükleniyorken düğme gösterge gösterir, dokunuş yok | 0003 AC-5 | `yükleniyorken düğme ... DS-05` |
| DS-06 | Hata ve boş durum görünümleri | 0003 AC-6 | `hata görünümü ... DS-06`, `boş görünüm ... DS-06` |
| DS-07 | Hata snackbarı `colorScheme.error` | 0003 AC-7 | `hata snackbarı hata rengiyle gösterilir DS-07` |
| DS-08 | Placeholder UC kodu ve sorumluyu gösterir | 0003 AC-8 | `placeholder ekranı UC kodu ve sorumluyu gösterir DS-08` |
| DS-09 | Marka başlığı: logo, ROOMLY, lime alt başlık | 0003 AC-11 | `marka başlığı logo, ROOMLY ve alt başlığı gösterir DS-09` |

## Spec 0004 · Kayıt, giriş ve oturum (UC1)

Backend entegrasyon testleri `backend/tests/Roomly.Api.IntegrationTests/Auth/`, unit testler `backend/tests/Roomly.Api.UnitTests/Features/Auth/`, mobil testler `mobile/test/core/` ve `mobile/test/features/auth/` altında.

| ID | Gereksinim | Spec | Testler |
|---|---|---|---|
| AUTH01 | Kayıt 201, kullanıcı yazılır, `user_name = email` | [0004 AC-1](specs/0004-auth-register-login.md) | `RegisterLoginTests.Register_WithValidInput_Returns201AndStoresUser_AUTH01` |
| AUTH02 | Kayıt doğrulaması (ad, e-posta, şifre kuralları) | 0004 AC-2 | `RegisterLoginTests.*_AUTH02` (5 durum), `AuthUnitTests.RegisterValidator_*_AUTH02` |
| AUTH03 | Kayıtlı e-posta 409, paralel kayıtta da | 0004 AC-3 | `RegisterLoginTests.*_AUTH03` (2 test) |
| AUTH04 | Giriş; yanlış, kayıtsız, silinmiş aynı 401 | 0004 AC-4 | `RegisterLoginTests.Login_*_AUTH04` (2 test) |
| SEC-01 | JWT kimlik doğrulama, şifre politikası ve 5 hatalı deneme kilidi (15 dk) | 0004 AC-2, AC-5, AC-7 | `RegisterLoginTests.Login_AfterFiveFailures_LocksAccountUntilLockoutEnds_SEC01`; şifre politikası AUTH02, JWT AUTH07 testleri |
| SEC-04 | login, register ve refresh için IP başına dakikada 10 istek (`/me` ve logout sınır dışı) | 0004 AC-6 | `RateLimitTests.Auth_EleventhRequestInWindow_Returns429_SEC04`, `RateLimitTests.MeAndLogout_AreNotRateLimited_WhileLoginIs_SEC04` |
| AUTH07 | JWT claim'leri, 15 dk; geçersiz / süresi dolmuş 401 | 0004 AC-7 | `TokenTests.*_AUTH07` (2 test), `AuthUnitTests.JwtIssuer_*_AUTH07` |
| AUTH08 | Refresh token 43 karakter, yalnızca özeti, 7 gün | 0004 AC-8 | `TokenTests.Register_StoresOnlyHashOfRefreshTokenWithSevenDayExpiry_AUTH08`, `AuthUnitTests.RefreshTokenGenerator_*_AUTH08` |
| AUTH09 | Rotasyon aynı ailede; süresi dolmuş / bilinmeyen 401 | 0004 AC-9 | `TokenTests.Refresh_*_AUTH09` (2 test) |
| AUTH10 | Yeniden kullanımda aile iptali; paralelde tek başarı | 0004 AC-10 | `TokenTests.Refresh_*_AUTH10` (2 test) |
| AUTH11 | Logout aileyi iptal eder, idempotent | 0004 AC-11 | `TokenTests.Logout_RevokesFamilyAndIsIdempotent_AUTH11` |
| AUTH12 | `me` kullanıcı ve grup ya da `null` | 0004 AC-12 | `TokenTests.Me_ReturnsUserAndGroupOrNull_AUTH12` |
| SEC-07 | Loglarda düz e-posta, şifre, token yok; anahtar doğrulaması | 0004 AC-13 | `RegisterLoginTests.AuthLogs_*_SEC07`, `AuthUnitTests.*_SEC07` |
| SEC-05 | Token'lar yalnızca güvenli depoda; çıkışta silinir | 0004 AC-14 | `session_controller_test.dart` (`... SEC-05`, 2 test) |
| AUTH-15 | Bearer, tek uçuşlu refresh, bir kez tekrar, oturum düşmesi | 0004 AC-15 | `auth_interceptor_test.dart` (5 test), `session_controller_test.dart` (1 test) |
| AUTH-16 | Oturuma göre yönlendirme, açılışta geri yükleme | 0004 AC-16 | `session_redirect_test.dart` (5 test), `session_controller_test.dart` (3 test), `auth_screens_test.dart` (1 test) |
| AUTH-17 | Giriş / kayıt ekranları, doğrulama ve hata mesajları | 0004 AC-17 | `auth_screens_test.dart` (7 test) |
| AUTH-18 | Mock auth akışı | 0004 AC-18 | `session_controller_test.dart` (`mock repository`, 2 test) |

## Spec 0005 · Dashboard iskeleti ve modül kaydı

Testler `mobile/test/features/dashboard/dashboard_test.dart` ve `mobile/test/core/module_registry_test.dart` altında.

| ID | Gereksinim | Spec | Testler |
|---|---|---|---|
| DASH-1 | Gruplu kullanıcı Ana Sayfa'da grup adı, tür, rol | [0005 AC-1](specs/0005-dashboard-module-registry.md) | `gruplu kullanıcı açılışta ... DASH-1` |
| DASH-2 | Alt bar 5 sekme, sekme durumu korunur | 0005 AC-2 | `alt bar 5 sekme ... DASH-2`, `sekmeler kendi gezinme durumunu korur DASH-2` |
| DASH-3 | Diğer: profil, 5 modül, sistem durumu, çıkış | 0005 AC-3 | `Diğer profil ... DASH-3` |
| DASH-4 | Ana Sayfa'da 8 kart, dokununca modül | 0005 AC-4 | `Ana Sayfa da 8 modül kartı ... DASH-4` |
| DASH-5 | Her placeholder rotası açılır | 0005 AC-5 | `her placeholder rotası açılır DASH-5` |
| DASH-6 | `AppModule` tanımı, yollar, modülün kendi ekranı ve kartı | 0005 AC-6 | `registry 8 modülü ... DASH-6`, `modülün kendi ekranı ... DASH-6` |
| DASH-7 | Registry kuralları | 0005 AC-7 | `module_registry_test.dart` (`DASH-7`, 2 test) |
| DASH-8 | Grupsuz kullanıcı modül rotasına giremez | 0005 AC-8 | `grupsuz kullanıcı modül rotasına giremez DASH-8` |

## Spec 0006 · Davet koduyla katılım (UC3)

Servis düzeyi entegrasyon testleri (gerçek Postgres + sahte saat) `backend/tests/Roomly.Api.IntegrationTests/Groups/JoinGroupServiceTests.cs`, HTTP testleri `JoinGroupEndpointTests.cs`, unit testler `backend/tests/Roomly.Api.UnitTests/Features/Groups/InviteCodeFormatTests.cs`, mobil testler `mobile/test/features/invites/join_test.dart`.

| ID | Gereksinim | Spec | Testler |
|---|---|---|---|
| JOIN01 | Geçerli kodla üye olarak katılım, kod tekrar kullanılabilir | [0006 AC-1](specs/0006-join-with-invite-code.md) | `JoinGroupServiceTests.Join_WithValidCode_*_JOIN01`, `JoinGroupEndpointTests.Join_OverHttp_*_JOIN01` |
| JOIN02 | Normalizasyon ve biçim kontrolü | 0006 AC-2 | `JoinGroupServiceTests.*_JOIN02` (4 durum), `InviteCodeFormatTests.*_JOIN02`, `join_test.dart` (`JOIN-2`) |
| JOIN03 | Bilinmeyen ya da kapalı grup kodu `INVITE_INVALID` | 0006 AC-3 | `JoinGroupServiceTests.Join_WithUnknownCodeOrClosedGroup_*_JOIN03` |
| BND-03 | Tam 48. saatte kabul, 48 saat + 1 sn'de `INVITE_EXPIRED` | 0006 AC-4 | `JoinGroupServiceTests.Join_AtExactlyFortyEightHours_Succeeds_BND03`, `Join_OneSecondAfterExpiry_ReturnsInviteExpired_BND03` |
| JOIN05 | İptal edilmiş kod `INVITE_REVOKED`, süresi dolmuşa göre öncelikli | 0006 AC-5 | `JoinGroupServiceTests.Join_WithRevokedCode_*_JOIN05` |
| JOIN06 | `ALREADY_MEMBER` (süre ve iptalden önce), `ALREADY_IN_GROUP` | 0006 AC-6, AC-9 | `JoinGroupServiceTests.*_JOIN06` (2 test) |
| BND-01 | Dolu grupta `CAPACITY_EXCEEDED`; paralel katılımda kapasite aşılmaz | 0006 AC-7, AC-8 | `JoinGroupServiceTests.Join_WhenGroupIsFull_*_BND01`, `Join_ConcurrentRequests_NeverExceedCapacity_BND01` |
| TRG-01 | Kurallar backend'de `FOR UPDATE` ile kilitli tek transaction içinde; yarışan istekler 500 vermez | 0006 AC-8 | `JoinGroupServiceTests.*_TRG01` (2 test), `Join_ConcurrentRequests_NeverExceedCapacity_BND01` |
| JOIN10 | Rate limit, 401, hata gövdesinde `code`, düz kod loglanmaz | 0006 AC-10 | `JoinGroupEndpointTests.*_JOIN10` (3 test) |
| JOIN-11 | Katılım ekranı: biçim, sunucu hatası, `?code=` | 0006 AC-11 | `join_test.dart` (`JOIN-11`, 3 test) |
| JOIN-12 | Başarıda Ana Sayfa ve snackbar | 0006 AC-12 | `join_test.dart` (`JOIN-12`) |
| JOIN-13 | Mock katılım kodları | 0006 AC-13 | `join_test.dart` (`mock katılım`, `JOIN-13`) |

## Spec 0007 · Ortak alışveriş listesi (UC8)

HTTP entegrasyon testleri (gerçek Postgres) `backend/tests/Roomly.Api.IntegrationTests/Shopping/ShoppingEndpointTests.cs`, unit testler `backend/tests/Roomly.Api.UnitTests/Features/Shopping/ShoppingUnitTests.cs`, mobil testler `mobile/test/features/shopping/shopping_test.dart`.

| ID | Gereksinim | Spec | Testler |
|---|---|---|---|
| SHOP-01 | Liste sırası; ekleyen ve alan kişi görünür | [0007 AC-1](specs/0007-shopping-list.md) | `ShoppingEndpointTests.AddMarkAndList_ShowsWhoAddedAndWhoBought_InListOrder_SHOP01`, `shopping_test.dart` (`SHOP-01`) |
| SHOP-02 | Ürün ekleme 201 + `Location`; metin kırpılır, zaman `IClock`'tan | 0007 AC-2 | `ShoppingEndpointTests.Add_Returns201WithLocation_SHOP02`, `ShoppingUnitTests.Add_TrimsInputAndUsesClock_SHOP02`, `shopping_test.dart` (`SHOP-02`) |
| SHOP-03 | Ad 1–100, miktar en fazla 50 karakter; aksi `VALIDATION_FAILED` | 0007 AC-3 | `ShoppingUnitTests.AddValidator_*_SHOP03` (2 test), `ShoppingEndpointTests.Add_WithInvalidInput_ReturnsValidationFailed_SHOP03`, `shopping_test.dart` (`SHOP-03`) |
| SHOP-04 | Alındı işareti idempotent; yarışan isteklerde ilk alan korunur | 0007 AC-4 | `ShoppingEndpointTests.MarkBought_IsIdempotentAndKeepsFirstBuyer_EvenWhenConcurrent_SHOP04`, `BoughtByAndBoughtAt_MustBeSetTogether_SHOP04`, `shopping_test.dart` (`SHOP-04`) |
| SHOP-05 | İşareti her üye geri alabilir | 0007 AC-5 | `ShoppingEndpointTests.UnmarkBought_ClearsBuyer_AndAnyMemberCanUndo_SHOP05`, `shopping_test.dart` (`SHOP-05`) |
| SHOP-06 | Silme yalnızca ekleyen ya da yönetici; diğerlerine 403 `SHOPPING_FORBIDDEN` | 0007 AC-6 | `ShoppingUnitTests.CanDelete_OnlyAdderOrAdmin_SHOP06`, `Delete_ByOtherMember_ReturnsForbiddenAndKeepsItem_SHOP06`, `ShoppingEndpointTests.Delete_AllowedForAdderAndAdmin_ForbiddenForOtherMembers_SHOP06`, `shopping_test.dart` (`SHOP-06`, 3 test) |
| SHOP-07 | Üye olmayana 404 `SPACE_NOT_FOUND`, başka alanın ürünü 404, oturumsuz 401 | 0007 AC-7 | `ShoppingUnitTests.EveryOperation_WhenNotMember_ReturnsSpaceNotFoundWithoutTouchingItems_SHOP07`, `ShoppingEndpointTests.OutsidersAndOtherGroupsItems_AreHidden_AndAnonymousIsUnauthorized_SHOP07`, `shopping_test.dart` (`SHOP-07`) |
| SHOP-08 | Mobil liste ekranı: bölümler, ekleme, işaretleme, silme, boş ve hata durumu | 0007 AC-8 | `shopping_test.dart` (`SHOP-08`, 3 test) |

## Spec 0008 · Kural önerme ve oylama (UC9)

HTTP entegrasyon testleri (gerçek Postgres) `backend/tests/Roomly.Api.IntegrationTests/Rules/RulesEndpointTests.cs`, unit testler `backend/tests/Roomly.Api.UnitTests/Features/Rules/RulesUnitTests.cs`, mobil testler `mobile/test/features/rules/rules_test.dart`.

| ID | Gereksinim | Spec | Testler |
|---|---|---|---|
| RULE-01 | Liste sırası; sayılar, `requiredYes` ve kendi oy görünür | [0008 AC-1](specs/0008-rule-voting.md) | `RulesEndpointTests.ProposeAndList_ShowsProposerYesAndPendingFirst_RULE01`, `RulesUnitTests.Mapper_ShowsOwnVoteAndRequiredYesOnlyWhilePending_RULE01`, `rules_test.dart` (`RULE-01`) |
| RULE-02 | Öneri 201; metin 1–200 karakter; önerenin oyu otomatik evet | 0008 AC-2 | `RulesEndpointTests.Propose_Returns201AndTrimsText_RULE02`, `InvalidBodies_ReturnValidationFailed_RULE02_RULE03`, `RulesUnitTests.ProposeValidator_*_RULE02` (2 test), `rules_test.dart` (`RULE-02`, 3 test) |
| RULE-03 | Oy verme; `approve` zorunlu | 0008 AC-3 | `RulesUnitTests.VoteValidator_RequiresApprove_RULE03`, `RulesEndpointTests.InvalidBodies_ReturnValidationFailed_RULE02_RULE03`, `rules_test.dart` (`RULE-03`) |
| RULE-04 | Salt çoğunluk: `floor(üye/2)+1` evet kabul, çoğunluk imkânsızsa ret; tek üyede anında kabul | 0008 AC-4 | `RulesUnitTests.RequiredYes_*_RULE04`, `Evaluate_*_RULE04`, `Vote_ReachingMajority_*_RULE04`, `Propose_InSingleMemberSpace_*_RULE04`, `RulesEndpointTests.*_RULE04` (3 test), `rules_test.dart` (`RULE-04`, 2 test) |
| RULE-05 | Sonuçlanmış öneriye oy 409 `RULE_NOT_PENDING`, durum değişmez | 0008 AC-5 | `RulesUnitTests.Vote_OnDecidedRule_ReturnsNotPendingAndWritesNothing_RULE05`, `RulesEndpointTests.Vote_OnDecidedRule_ReturnsRuleNotPendingAndKeepsStatus_RULE05`, `rules_test.dart` (`RULE-05`) |
| RULE-06 | Üye başına tek oy (öneren dahil) 409 `ALREADY_VOTED`; birincil anahtar korur | 0008 AC-6 | `RulesUnitTests.Vote_WhenAlreadyVoted_ReturnsAlreadyVotedAndWritesNothing_RULE06`, `RulesEndpointTests.Vote_Twice_IncludingProposer_ReturnsAlreadyVoted_RULE06`, `DuplicateVoteRow_IsRejectedByPrimaryKey_RULE06`, `rules_test.dart` (`RULE-06`, 2 test) |
| RULE-07 | `FOR UPDATE` kilidiyle tek transaction; yarışan oylar tek sayılır, öneri bir kez sonuçlanır | 0008 AC-7 | `RulesEndpointTests.ConcurrentVotes_FromSameUser_CountOnce_RULE07`, `ConcurrentDecidingVotes_DecideOnce_AndLaterVoterGetsNotPending_RULE07` |
| RULE-08 | Üye olmayana 404 `SPACE_NOT_FOUND`, başka alanın önerisi 404 `RULE_NOT_FOUND`, oturumsuz 401 | 0008 AC-8 | `RulesUnitTests.EveryOperation_WhenNotMember_ReturnsSpaceNotFoundWithoutTouchingRules_RULE08`, `RulesEndpointTests.OutsidersOtherGroupsRulesAndAnonymous_AreRefused_RULE08` |
| RULE-09 | Mobil kurallar ekranı: bölümler, durum etiketleri, oy düğmeleri, öneri sayfası, boş ve hata durumu | 0008 AC-9 | `rules_test.dart` (`RULE-09`, 4 test) |
## Spec 0009 · Borç görüntüleme ve hesaplaşma (UC5)

Entegrasyon testleri `backend/tests/Roomly.Api.IntegrationTests/Debts/DebtEndpointTests.cs`, unit testler `backend/tests/Roomly.Api.UnitTests/Features/Debts/DebtUnitTests.cs`, mobil testler `mobile/test/features/debts/debts_test.dart`.

| ID | Gereksinim | Spec | Testler |
|---|---|---|---|
| DEBT-01 | `GET /debts` üyeler, kişi başına bakiye ve sıralı borç listesini birlikte döner; durum ve yetkiler istek sahibine göre | [0009 AC-1](specs/0009-debts.md) | `DebtEndpointTests.AddListAndBalances_ShowPartiesAndNetAmounts_DEBT01`, `DebtUnitTests.StatusOf_DerivesFromTimestamps_DEBT01`, mobil `özet JSON u üyeler, bakiyeler ve borçlarla okunur DEBT-01` |
| DEBT-02 | Borç açma: `createdBy` istek sahibi, taraf olmayan 403 `DEBT_FORBIDDEN`, üye olmayan taraf 400 `DEBT_PARTY_NOT_MEMBER`; veritabanı aynı kişiyi iki tarafta kabul etmez | 0009 AC-2 | `DebtEndpointTests.Add_Returns201WithLocation_DEBT02`, `Add_WhenRequesterIsNotPartyOrPartyIsNotMember_IsRejected_DEBT02`, `Database_RejectsNonPositiveAmountAndSamePartyOnBothSides_DEBT03_DEBT02`, `DebtUnitTests.Add_TrimsDescriptionAndUsesClock_DEBT02`, `Add_WhenRequesterIsNotPartyOrPartyIsNotMember_IsRejected_DEBT02`, mobil `sözleşme yolları DEBT-02 ...` |
| DEBT-03 | Tutar 0,01–999999,99 ve en fazla iki ondalık, açıklama 1–100 karakter, taraflar zorunlu ve farklı; istemcide Türkçe tutar okuma belirsiz girdiyi reddeder | 0009 AC-3 | `DebtEndpointTests.Add_WithInvalidInput_ReturnsValidationFailed_DEBT03` (6 durum), `DebtUnitTests.AddValidator_ChecksAmountAndDescription_DEBT03` (9 durum), `AddValidator_ChecksParties_DEBT03`, mobil `tutar hem virgülle hem noktayla doğru okunur DEBT-03`, `belirsiz ya da geçersiz tutar yanlış değere dönüşmez DEBT-03`, `istemci doğrulaması sunucuyla aynı sınırları uygular DEBT-03` |
| DEBT-04 | Hesaplaşma bildirimini yalnızca borçlu yapar, ilk bildirim korunur, kapanmış borçta 409 | 0009 AC-4 | `DebtEndpointTests.SettleRequestAndConfirm_CloseTheDebt_AndAreIdempotent_DEBT04_DEBT05`, `DebtUnitTests.Decorate_GivesDebtorAndCreditorOnlyTheirOwnActions_DEBT04_DEBT05_DEBT06`, `Transitions_CheckPartyAndStatusBeforeWriting_DEBT04_DEBT06_DEBT07`, mobil `ödedim bildirimi ve yetkili eylemler DEBT-04 DEBT-06` |
| DEBT-05 | Onayı yalnızca alacaklı verir, açık borçtan da kapatılabilir, yarışan iki istekte tek kapanış zamanı | 0009 AC-5 | `DebtEndpointTests.SettleRequestAndConfirm_CloseTheDebt_AndAreIdempotent_DEBT04_DEBT05`, `DebtUnitTests.Decorate_GivesDebtorAndCreditorOnlyTheirOwnActions_DEBT04_DEBT05_DEBT06`, mobil `durum ve kapanmış borç JSON dan okunur DEBT-04 DEBT-05`, `borç eklenir, silinir ve onaylanır DEBT-02 DEBT-05 DEBT-07` |
| DEBT-06 | Reddetme borcu `Open` yapar; yalnızca alacaklı, yalnızca beklemedeyken (`DEBT_NOT_PENDING`) | 0009 AC-6 | `DebtEndpointTests.Reject_ReopensTheDebt_AndNeedsAPendingRequest_DEBT06`, `DebtUnitTests.Transitions_CheckPartyAndStatusBeforeWriting_DEBT04_DEBT06_DEBT07`, mobil `ödedim bildirimi ve yetkili eylemler DEBT-04 DEBT-06` |
| DEBT-07 | Silme yalnızca kaydı açan ya da yönetici için; kapanmış borç silinemez (409) | 0009 AC-7 | `DebtEndpointTests.Delete_AllowedForCreatorAndAdmin_ForbiddenForOthers_AndNotWhenSettled_DEBT07`, `DebtUnitTests.CanDelete_OnlyCreatorOrAdmin_DEBT07` (3 durum), `Decorate_SettledDebtHasNoActions_DEBT07`, mobil `sunucu hatası kodla ApiException olur DEBT-07 DEBT-09` |
| DEBT-08 | Net bakiye yalnızca kapanmamış borçlardan, aynı kişiyle netleşir, sıfır net gösterilmez; farklı kişilerin borçları birbirini mahsup etmez | 0009 AC-8 | `DebtUnitTests.Balances_NetsOpenDebtsPerPersonAndIgnoresSettled_DEBT08`, `Balances_HidesPeopleWhoseDebtsCancelOut_DEBT08`, mobil `farklı kişilere olan borçlar birbirini mahsup etmez DEBT-08`, `özet kartı alacak ve borcu ayrı satırda gösterir DEBT-08`, `net durum, bakiye ve bölümler gösterilir DEBT-08 DEBT-10` |
| DEBT-09 | Üye olmayana 404 `SPACE_NOT_FOUND`, başka alanın borcuna 404 `DEBT_NOT_FOUND`, oturumsuza 401 | 0009 AC-9 | `DebtEndpointTests.OutsidersAndOtherGroupsDebts_AreHidden_AndAnonymousIsUnauthorized_DEBT09`, `DebtUnitTests.EveryOperation_WhenNotMember_ReturnsSpaceNotFoundWithoutTouchingDebts_DEBT09`, mobil `sunucu hatası kodla ApiException olur DEBT-07 DEBT-09` |
| DEBT-10 | Borçlar ekranı: özet kartı (borç yokken de), kişi bazlı bakiyeler, açık / kapanmış bölümleri, yetkiye göre eylemler, boş ve hata durumları, mock mod | 0009 AC-10 | mobil `net durum, bakiye ve bölümler gösterilir DEBT-08 DEBT-10`, `boş listede özet ve ekleme korunur, hata gösterilir DEBT-10`, `tutar Türkçe biçimde gösterilir DEBT-10`, `borç eklenir, silinir ve onaylanır DEBT-02 DEBT-05 DEBT-07` |

## Scope #5 · Yerel ortam ve demo veri

Entegrasyon testleri `backend/tests/Roomly.Api.IntegrationTests/DevSeed/DevDataSeederTests.cs` altında. Kararlar spec 0001 (Yerel geliştirme, Seed) ve spec 0002 (Follow-up).

| ID | Gereksinim | Spec | Testler |
|---|---|---|---|
| SEED01 | Seed tekrar çalışınca demo yönetici, grup ve kod bir kez oluşur; kod biçimi kontrol edilir | [0001 Seed](specs/0001-stack-architecture/index.md) | `DevDataSeederTests.*_SEED01` (2 test) |
| SEED02 | Demo yönetici giriş yapabilir, yeni kullanıcı demo kodla katılabilir | 0001 Seed | `DevDataSeederTests.Seed_AdminCanLogInAndNewUserCanJoinWithSeededCode_SEED02` |
