class AppConstants {
  AppConstants._();

  /// Bangladesh Taka (BDT) symbol for amounts shown in the UI.
  static const String currencySymbol = '৳';

  /// Shown on Settings and Help. Keep these in sync.
  static const String appVersion = '1.2.3';

  // API Base URL - Update this to your production URL
  static const String baseUrl = 'https://crms.apptriangle.com';

  // API Endpoints
  static const String authLogin = '/api/auth/login';
  static const String authLogout = '/api/auth/logout';
  static const String authChangePassword = '/api/auth/change-password';

  static const String users = '/api/users';
  static const String usersMe = '/api/users/me';
  static const String usersMeDeactivate = '/api/users/me/deactivate';

  static const String companies = '/api/companies';
  static const String contacts = '/api/contacts';
  static const String tasks = '/api/tasks';
  static const String sales = '/api/sales';
  static const String orders = '/api/orders';
  static const String renewals = '/api/renewals';
  static const String renewalsBin = '/api/renewals/bin';
  static const String renewalsRestore = '/api/renewals/restore';
  static const String statusConfig = '/api/status-config';
  static const String companyProfile = '/api/company-profile';
  static const String currencies = '/api/currencies';
  static const String expenses = '/api/expenses';

  /// RBAC — effective permissions + nav keys for the signed-in user.
  static const String rbacMe = '/api/rbac/me';
  static const String rbacPages = '/api/rbac/pages';

  /// Foreground poll for [rbacMe]. Uses [RbacNotifier.load] with `silent: true` so the UI
  /// does not flash; interval is a balance vs frequent server sync.
  static const Duration rbacForegroundPollInterval = Duration(seconds: 20);
  static const String expensePurposes = '/api/expense-purposes';
  static const String notifications = '/api/notifications';
  static const String notificationsReadAll = '/api/notifications/read-all';
  static String notificationRead(String notificationId) =>
      '/api/notifications/$notificationId/read';
  static String notificationById(String notificationId) =>
      '/api/notifications/$notificationId';
  static const String notificationsDeviceRegister =
      '/api/notifications/device/register';
  static const String notificationsDeviceRemove =
      '/api/notifications/device/remove';

  // Attendance endpoints
  static const String attendanceToday = '/api/attendance/today';
  static const String attendanceCheckIn = '/api/attendance/check-in';
  static const String attendanceCheckOut = '/api/attendance/check-out';
  static const String attendanceRecords = '/api/attendance/records';

  /// Admin only — all users' attendance (`?period=&userId=`).
  static const String attendanceAll = '/api/attendance/all';

  /// Late check-in reconciliation (see Postman Attendance).
  static const String attendanceReconciliations = '/api/attendance/reconciliations';
  static String attendanceReconciliationReview(String reconciliationId) =>
      '/api/attendance/reconciliations/$reconciliationId/review';

  // Shifts (HR — required for check-in/out; see Postman "Shifts")
  static const String shifts = '/api/shifts';
  static const String shiftsAssign = '/api/shifts/assign';
  static String shiftById(String shiftId) => '/api/shifts/$shiftId';

  /// Leave requests (base path used by backend sub-routes).
  /// "My leaves" — backend route is `/my` (not `/me`).
  static const String leavesMy = '/api/leaves/my';
  static const String leavesTeam = '/api/leaves/team';
  static const String leavesAll = '/api/leaves/all';
  static const String leavesApply = '/api/leaves/apply';
  static const String leavesTypes = '/api/leaves/types';
  static const String leavesTypesAll = '/api/leaves/types/all';
  static const String leavesReportingManager = '/api/leaves/is-reporting-manager';
  static const String leavesCalculateDays = '/api/leaves/calculate-days';

  static String leavesTypeById(String leaveTypeId) =>
      '/api/leaves/types/$leaveTypeId';
  static String leavesBalances(String userId) =>
      '/api/leaves/balances/$userId';
  static const String leavesWeekends = '/api/leaves/weekends';
  static String leavesWeekendById(String weekendId) =>
      '/api/leaves/weekends/$weekendId';
  static const String leavesHolidays = '/api/leaves/holidays';
  static String leavesHolidayById(String holidayId) =>
      '/api/leaves/holidays/$holidayId';

  /// Full HR record for a user (may include nested shift). Admin or HR module access.
  static String hrInfo(String userId) => '/api/hr/info/$userId';

  static String leavesById(String leaveId) => '/api/leaves/$leaveId';
  static String leavesApprove(String leaveId) => '/api/leaves/$leaveId/approve';
  static String leavesReject(String leaveId) => '/api/leaves/$leaveId/reject';

  /// Document approvals (quotes are RFQs).
  static const String rfqs = '/api/rfqs';
  static String rfqById(String id) => '/api/rfqs/$id';
  static String rfqApprove(String id) => '/api/rfqs/$id/approve';
  static String rfqReject(String id) => '/api/rfqs/$id/reject';

  static const String accountInvoices = '/api/account-invoices';
  static String accountInvoiceById(String id) => '/api/account-invoices/$id';
  static String accountInvoiceApprove(String id) =>
      '/api/account-invoices/$id/approve';
  static String accountInvoiceReject(String id) =>
      '/api/account-invoices/$id/reject';

  static const String accountBills = '/api/account-bills';
  static String accountBillById(String id) => '/api/account-bills/$id';
  static String accountBillApprove(String id) => '/api/account-bills/$id/approve';
  static String accountBillReject(String id) => '/api/account-bills/$id/reject';

  static const String purchaseOrders = '/api/purchase-orders';
  static String purchaseOrderById(String id) => '/api/purchase-orders/$id';
  static String purchaseOrderApprove(String id) =>
      '/api/purchase-orders/$id/approve';
  static String purchaseOrderReject(String id) =>
      '/api/purchase-orders/$id/reject';

  // Lunch module (`pageKey: lunch`)
  static const String lunchSettings = '/api/lunch/settings';
  static const String lunchDashboard = '/api/lunch/dashboard';
  static const String lunchPollsToday = '/api/lunch/polls/today';
  static const String lunchPolls = '/api/lunch/polls';
  static String lunchPollById(String pollId) => '/api/lunch/polls/$pollId';
  static String lunchPollStatus(String pollId) =>
      '/api/lunch/polls/$pollId/status';
  static String lunchPollVote(String pollId) => '/api/lunch/polls/$pollId/vote';
  static String lunchPollSummary(String pollId) =>
      '/api/lunch/polls/$pollId/summary';
  static const String lunchVotesHistory = '/api/lunch/votes/history';
  static const String lunchBalanceMe = '/api/lunch/balance/me';
  static const String lunchBalanceTransactions =
      '/api/lunch/balance/transactions';
  static const String lunchBalanceEmployees = '/api/lunch/balance/employees';
  static const String lunchBalanceAdjust = '/api/lunch/balance/adjust';

  // Storage Keys
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';
  static const String refreshTokenKey = 'refresh_token';

  /// Legacy single-account keys (migrated to [savedLoginAccountsKey] on read).
  static const String rememberMeEnabledKey = 'remember_me_enabled';
  static const String rememberedEmailKey = 'remembered_login_email';
  static const String rememberedPasswordKey = 'remembered_login_password';

  /// JSON array of `{ "email", "password" }` — multiple saved logins.
  static const String savedLoginAccountsKey = 'saved_login_accounts_v1';

  // Timeouts
  static const int connectTimeout = 30000;
  static const int receiveTimeout = 30000;
  static const int sendTimeout = 30000;

  // Retry
  static const int maxRetries = 3;

  /// Help & Support inbox.
  static const String supportEmail = 'eshita@apptriangle.com';

  /// Optional public help/doc URL; leave empty to hide “Help center” on Help & Support.
  static const String helpCenterUrl = '';
}
