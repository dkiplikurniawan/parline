// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ParLine';

  @override
  String get demoDisclosure =>
      'Demo data — simulated for a fictional chain, not real business results.';

  @override
  String get demoAccountsDisclosure =>
      'Demo accounts · simulated data for a fictional retail chain.';

  @override
  String get demoChip => 'Demo';

  @override
  String get mockModeLabel => 'Demo/offline mock mode';

  @override
  String get mockModeHelper => 'Uses built-in sample data. No server needed.';

  @override
  String get signInTitle => 'Sign in to ParLine';

  @override
  String get loginTagline => 'Offline-first stock counts and calibrated restock advice.';

  @override
  String get demoRole => 'Demo role';

  @override
  String get roleStaff => 'Branch staff';

  @override
  String get roleManager => 'Area manager';

  @override
  String get username => 'Username';

  @override
  String get password => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get signIn => 'Sign in';

  @override
  String get signingIn => 'Signing in…';

  @override
  String get usernameRequired => 'Enter your username.';

  @override
  String get passwordRequired => 'Enter your password.';

  @override
  String get errorInvalidCredentials => 'Username or password is incorrect.';

  @override
  String get errorServerUnreachable =>
      'Can\'t reach the server. Turn on mock mode to explore with sample data.';

  @override
  String get useMockMode => 'Use mock mode';

  @override
  String get navHome => 'Home';

  @override
  String get navInventory => 'Inventory';

  @override
  String get navScan => 'Scan';

  @override
  String get navOutbox => 'Outbox';

  @override
  String get navSettings => 'Settings';

  @override
  String navBadge(int count) {
    return '$count waiting';
  }

  @override
  String get navOverview => 'Overview';

  @override
  String get navOrders => 'Orders';

  @override
  String get navAccuracy => 'Accuracy';

  @override
  String get statusCritical => 'Critical';

  @override
  String get statusLow => 'Low';

  @override
  String get statusHealthy => 'Healthy';

  @override
  String get statusOverstock => 'Overstock';

  @override
  String get statusExpiry => 'Expiry risk';

  @override
  String get statusPending => 'Pending sync';

  @override
  String get statusConflict => 'Needs review';

  @override
  String get statusSynced => 'Synced';

  @override
  String get statusFailed => 'Failed · retrying';

  @override
  String get statusSyncing => 'Syncing…';

  @override
  String get statusDraft => 'Draft';

  @override
  String get statusApproved => 'Approved';

  @override
  String get statusRejected => 'Rejected';

  @override
  String get reasonOutOfStock => 'Out of stock';

  @override
  String get reasonCoverBelowLeadTime => 'Runs out before the next delivery';

  @override
  String get reasonCoverBelowSafety => 'Below safety cover';

  @override
  String get reasonSellThrough => 'Won\'t sell before expiry';

  @override
  String get reasonExpiringSoon => 'Expiring within 48 hours';

  @override
  String get reasonExcessCover => 'More than 45 days of cover';

  @override
  String get reasonOk => 'Within target cover';

  @override
  String offlineBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count counts queued',
      one: '1 count queued',
      zero: 'no counts queued',
    );
    return 'You\'re offline · $_temp0';
  }

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncNowShort => 'Sync';

  @override
  String get syncWhenOnline => 'Sync when online';

  @override
  String pillPending(int count) {
    return '$count pending';
  }

  @override
  String pillConflict(int count) {
    return '$count to review';
  }

  @override
  String pillFailed(int count) {
    return '$count failed';
  }

  @override
  String get kpiExpiring => 'Expiring ≤ 48 h';

  @override
  String get welcomeBack => 'Welcome back';

  @override
  String get needsAttention => 'Needs attention';

  @override
  String ofItems(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'of $total items',
      one: 'of 1 item',
    );
    return '$_temp0';
  }

  @override
  String healthyShare(int count, String percent) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items healthy ($percent)',
      one: '1 item healthy ($percent)',
    );
    return '$_temp0';
  }

  @override
  String asOfDate(String date) {
    return 'As of $date';
  }

  @override
  String get seeAll => 'See all';

  @override
  String get mostUrgent => 'Most urgent now';

  @override
  String get homeEmpty => 'All stock looks healthy. Nothing urgent this shift.';

  @override
  String get viewInventory => 'View inventory';

  @override
  String conflictBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count counts need review',
      one: '1 count needs review',
    );
    return '$_temp0';
  }

  @override
  String get review => 'Review';

  @override
  String savedDataFrom(String time) {
    return 'Showing saved data from $time';
  }

  @override
  String couldNotRefresh(String time) {
    return 'Couldn\'t refresh. Showing data from $time.';
  }

  @override
  String get tryAgain => 'Try again';

  @override
  String get loadFailedTitle => 'Couldn\'t load this screen';

  @override
  String get searchHint => 'Search name or SKU';

  @override
  String get scanBarcode => 'Scan barcode';

  @override
  String get filterAll => 'All';

  @override
  String get sortBy => 'Sort';

  @override
  String get sortUrgency => 'Most urgent';

  @override
  String get sortName => 'Name';

  @override
  String get sortCover => 'Days of cover';

  @override
  String noMatch(String query) {
    return 'No items match \'$query\'. Check the spelling or scan the barcode.';
  }

  @override
  String get clearSearch => 'Clear search';

  @override
  String noItemsForStatus(String status) {
    return 'No items are $status right now.';
  }

  @override
  String get onHand => 'On hand';

  @override
  String get countAction => 'Count';

  @override
  String daysOfCover(String days) {
    return '$days days of cover';
  }

  @override
  String expiresOn(String date) {
    return 'exp. $date';
  }

  @override
  String expiringQty(String qty) {
    return '$qty expiring ≤ 48 h';
  }

  @override
  String localQty(String qty) {
    return 'Counted $qty on this phone';
  }

  @override
  String systemQty(String qty, String unit, String version) {
    return 'System: $qty $unit · v$version';
  }

  @override
  String get countedQty => 'Counted quantity';

  @override
  String get decrease => 'Decrease';

  @override
  String get increase => 'Increase';

  @override
  String get note => 'Note (optional)';

  @override
  String get saveCount => 'Save count';

  @override
  String get savedLocally => 'Saved on this phone · will sync';

  @override
  String get undo => 'Undo';

  @override
  String get qtyInvalid => 'Enter a whole number from 0 to 9,999.';

  @override
  String qtyMuchLower(String expected) {
    return 'Much lower than expected (~$expected). Double-check?';
  }

  @override
  String qtyMuchHigher(String expected) {
    return 'Much higher than expected (~$expected). Double-check?';
  }

  @override
  String get earlierConflict => 'An earlier count of this item needs review.';

  @override
  String get scanInstruction => 'Point at the barcode';

  @override
  String get startingCamera => 'Starting camera…';

  @override
  String get searchInstead => 'Search instead';

  @override
  String get torch => 'Torch';

  @override
  String get cameraDenied => 'Camera access is off. You can still search by name or SKU.';

  @override
  String get cameraUnavailable =>
      'No camera is available on this device. Search by name or SKU instead.';

  @override
  String unknownBarcode(String code) {
    return 'No item with barcode $code';
  }

  @override
  String get searchByName => 'Search by name';

  @override
  String get matchedFromCache => 'Matched from saved data';

  @override
  String outboxSummary(int pending, int conflicts) {
    return '$pending pending · $conflicts need review';
  }

  @override
  String lastSync(String time) {
    return 'Last sync $time';
  }

  @override
  String get neverSynced => 'Not synced yet';

  @override
  String get outboxEmpty => 'Everything\'s synced. Counts you save offline will wait here.';

  @override
  String get offlineWillSync => 'Offline · will sync automatically when you\'re back online';

  @override
  String retryIn(String seconds) {
    return 'retry in $seconds s';
  }

  @override
  String attempts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attempts',
      one: '1 attempt',
    );
    return '$_temp0';
  }

  @override
  String countedAt(String qty, String time) {
    return 'Counted $qty · $time';
  }

  @override
  String get conflictTitle => 'This item changed while you were offline';

  @override
  String get yourCount => 'Your count';

  @override
  String get serverCount => 'Server';

  @override
  String yourCountDetail(String qty, String time) {
    return '$qty · $time on this phone';
  }

  @override
  String serverCountDetail(String qty, String user) {
    return '$qty · updated by $user';
  }

  @override
  String keepMine(String qty) {
    return 'Keep my count ($qty)';
  }

  @override
  String useServer(String qty) {
    return 'Use server count ($qty)';
  }

  @override
  String get conflictHelp =>
      'Keep yours if you just counted it. Use the server count if someone recounted after you.';

  @override
  String get resolvedKeepMine => 'Your count will be sent again.';

  @override
  String get resolvedUseServer => 'Server count kept.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get languageChanged => 'Language changed to English';

  @override
  String get dataMode => 'Data';

  @override
  String get dataModeLive => 'Live API';

  @override
  String get dataModeMock => 'Demo mock data';

  @override
  String get dataModeHelp => 'Changing the data mode signs you out.';

  @override
  String get syncLog => 'Sync log';

  @override
  String get about => 'About & data disclaimer';

  @override
  String get account => 'Account';

  @override
  String get signOut => 'Sign out';

  @override
  String signOutUnsynced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count counts haven\'t synced',
      one: '1 count hasn\'t synced',
    );
    return '$_temp0. Sign out anyway? They stay on this phone.';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get signOutAnyway => 'Sign out anyway';

  @override
  String get syncLogEmpty => 'No sync attempts yet.';

  @override
  String get triggerManual => 'Manual';

  @override
  String get triggerAuto => 'Automatic';

  @override
  String get triggerReconnect => 'Back online';

  @override
  String syncLogEntry(int sent, int accepted, int duplicate, int conflict) {
    return '$sent sent · $accepted accepted · $duplicate duplicate · $conflict conflict';
  }

  @override
  String get aboutDataTitle => 'Simulated data';

  @override
  String get datasetId => 'Dataset';

  @override
  String get dataWindow => 'History';

  @override
  String get businessDate => 'Business date';

  @override
  String get randomSeed => 'Random seed';

  @override
  String get generator => 'Generator';

  @override
  String get modelTitle => 'Forecast model';

  @override
  String get metricsSource => 'Metrics come from metrics.json generated by forecasting.py.';

  @override
  String get usabilityStatus => 'Usability testing: [TO_BE_MEASURED]';

  @override
  String get licenses => 'Open-source licences';

  @override
  String overviewSummary(String amount, int count) {
    return '$amount at risk across $count branches today (simulated)';
  }

  @override
  String get moneyAtRisk => 'Money at risk';

  @override
  String riskAcrossBranches(int count) {
    return 'at risk across $count branches today (simulated)';
  }

  @override
  String draftsToReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count drafts to review',
      one: '1 draft to review',
      zero: 'No drafts to review',
    );
    return '$_temp0';
  }

  @override
  String criticalItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count critical items',
      one: '1 critical item',
    );
    return '$_temp0';
  }

  @override
  String get branchesTitle => 'Branches';

  @override
  String get riskStockout => 'Stockout risk';

  @override
  String get riskNone => 'No risk';

  @override
  String openDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open drafts',
      one: '1 open draft',
      zero: 'No open drafts',
    );
    return '$_temp0';
  }

  @override
  String lastCount(String time) {
    return 'Last count $time';
  }

  @override
  String get noCountYet => 'No counts yet';

  @override
  String get overviewEmpty => 'No exceptions across your branches today.';

  @override
  String offlineReadOnly(String time) {
    return 'Offline · showing data from $time';
  }

  @override
  String get stockoutRate => 'Stockout rate';

  @override
  String get wasteCost => 'Waste cost';

  @override
  String get lostSales => 'Est. lost sales';

  @override
  String get last28Days => 'Last 28 days';

  @override
  String get createDraft => 'Create PO draft';

  @override
  String reviewDraft(String id) {
    return 'Review draft PO-$id';
  }

  @override
  String branchEmpty(String branch) {
    return 'No exceptions in $branch.';
  }

  @override
  String get needsConnection => 'Connect to create or decide on orders.';

  @override
  String draftCreated(String id) {
    return 'Draft PO-$id created';
  }

  @override
  String get nothingToOrder => 'Nothing to order: current stock covers expected demand.';

  @override
  String orderQty(String qty, String unit) {
    return 'Order $qty $unit';
  }

  @override
  String likelyNeed(String low, String high, String days) {
    return 'likely need $low–$high over $days days';
  }

  @override
  String costLine(String stockout, String waste) {
    return 'Est. stockout risk $stockout · waste risk $waste';
  }

  @override
  String chartSummary(
    String days,
    String p50,
    String p10,
    String p90,
    String onHand,
    String cover,
  ) {
    return 'Next $days days: about $p50 expected, likely between $p10 and $p90. Current stock of $onHand lasts about $cover days.';
  }

  @override
  String get viewDaily => 'Daily demand';

  @override
  String get viewCover => 'Stock cover';

  @override
  String get showAsList => 'Show as list';

  @override
  String get showChart => 'Show chart';

  @override
  String get legendActual => 'Actual sales';

  @override
  String get legendSoldOut => 'Sold out — true demand was higher';

  @override
  String get legendP50 => 'Expected (p50)';

  @override
  String get legendRange => 'Likely range (p10–p90)';

  @override
  String get today => 'Today';

  @override
  String onHandLine(String qty) {
    return 'On hand $qty';
  }

  @override
  String get cumulativeDemand => 'Cumulative demand';

  @override
  String get whyThisNumber => 'Why this number?';

  @override
  String get howCalculated => 'How it\'s calculated';

  @override
  String get howCalculatedBody =>
      'The model forecasts daily demand quantiles. A calibration step, fitted on recent weeks the model never trained on, adjusts the range so the p90 is exceeded about 1 day in 10. The order covers demand from delivery day for the chosen horizon at the chosen service level, minus stock on hand and on order. For perishables it is capped at what can sell before expiry.';

  @override
  String coverageFootnote(String coverage) {
    return 'Range = calibrated p10–p90. Backtest p90 coverage: $coverage (simulated data).';
  }

  @override
  String get coverageUnavailable => 'Backtest coverage is not available yet.';

  @override
  String get noOrderNeeded => 'No order needed. Current stock covers expected demand.';

  @override
  String get forecastsNotReady => 'Forecasts aren\'t ready yet.';

  @override
  String get wasteCapApplied => 'Shelf-life cap applied';

  @override
  String get recommendedOrder => 'Recommended order';

  @override
  String get date => 'Date';

  @override
  String ordersDrafts(int count) {
    return 'Drafts ($count)';
  }

  @override
  String get ordersDecided => 'Decided';

  @override
  String get ordersEmpty => 'No drafts to review.';

  @override
  String get ordersDecidedEmpty => 'No decided orders yet.';

  @override
  String poTitle(String id) {
    return 'PO-$id';
  }

  @override
  String poItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String poValue(String value) {
    return 'Recommended $value';
  }

  @override
  String poHeader(String branch, String days, String level) {
    return '$branch · $days-day cover · $level service level';
  }

  @override
  String createdBy(String user, String time) {
    return 'Created by $user · $time';
  }

  @override
  String decidedBy(String user, String time) {
    return 'Decided by $user · $time';
  }

  @override
  String changedFrom(String qty) {
    return 'Changed from $qty';
  }

  @override
  String likelyRange(String low, String high) {
    return 'likely $low–$high';
  }

  @override
  String get approveOrder => 'Approve order';

  @override
  String get rejectOrder => 'Reject order';

  @override
  String get reject => 'Reject';

  @override
  String saveChanges(int count) {
    return 'Save changes ($count)';
  }

  @override
  String get discard => 'Discard';

  @override
  String get decisionsOffline =>
      'Connect to decide on orders. Decisions aren\'t queued offline, so two managers can\'t approve the same order twice.';

  @override
  String get alreadyDecided => 'This order was already decided.';

  @override
  String get approvedSnack => 'Order approved';

  @override
  String get rejectedSnack => 'Order rejected';

  @override
  String get modifiedSnack => 'Changes saved and order approved';

  @override
  String decisionReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get reasonTitleModify => 'Why are you changing this order?';

  @override
  String get reasonTitleReject => 'Why are you rejecting this order?';

  @override
  String get chipPromotion => 'Planned promotion';

  @override
  String get chipSupplier => 'Supplier shortage';

  @override
  String get chipEvent => 'Branch event or closure';

  @override
  String get chipStorage => 'Storage limit';

  @override
  String get chipForecast => 'Forecast looks wrong';

  @override
  String get reasonField => 'Reason (required)';

  @override
  String get reasonRequired => 'Add a reason so the team knows why this changed.';

  @override
  String get reasonTooLong => 'Keep the reason under 500 characters.';

  @override
  String get auditNote => 'This reason is saved to the audit log with your name.';

  @override
  String get accuracyIntro =>
      'How often the real demand stayed under our p90 \'safe\' number in past tests. Target: 90 %.';

  @override
  String get coverageTitle => 'p90 coverage by method';

  @override
  String get target90 => 'Target 90 %';

  @override
  String get metricsTable => 'Metrics by method';

  @override
  String get metricModel => 'Method';

  @override
  String get backtestDesign => 'Backtest design';

  @override
  String get evaluatedOnSimulated => 'Evaluated on simulated data for a fictional chain.';

  @override
  String get whyCalibration => 'Why calibration matters';

  @override
  String get whyCalibrationBody =>
      'An uncalibrated range can look reasonable yet be exceeded far more often than promised. Conformal calibration measures the model\'s real errors on recent weeks it never trained on and shifts the range until the p90 holds about 9 days in 10.';

  @override
  String get metricsUnavailable =>
      'Model metrics aren\'t available yet. Run forecasting.py to generate them.';

  @override
  String generatedAt(String time) {
    return 'Generated $time';
  }

  @override
  String get errorGeneric => 'Something went wrong. Try again.';

  @override
  String get errorNetwork => 'Can\'t reach the server. Check your connection and try again.';

  @override
  String get errorSessionExpired => 'Your session ended. Sign in again.';

  @override
  String units(String qty, String unit) {
    return '$qty $unit';
  }

  @override
  String branchAndSku(String branch, String sku) {
    return '$branch · $sku';
  }

  @override
  String get categoryBakery => 'Bakery';

  @override
  String get categoryBeverages => 'Beverages';

  @override
  String get categoryChilledDairy => 'Chilled & dairy';

  @override
  String get categoryHousehold => 'Household';

  @override
  String get categoryPantry => 'Pantry';

  @override
  String get categoryReadyMeals => 'Ready meals';

  @override
  String get categorySnacks => 'Snacks';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get expiryEmpty => 'Nothing expires in the next 48 hours.';

  @override
  String get undoTooLate => 'Already sent. Count the item again to correct it.';

  @override
  String get statusResolved => 'Resolved';

  @override
  String get retryNow => 'Retry now';

  @override
  String get simulateOffline => 'Simulate offline';

  @override
  String get simulateOfflineHelp =>
      'Blocks every request so you can test the outbox and saved data.';

  @override
  String get usabilityTitle => 'Usability research';

  @override
  String get sourceLabel => 'Source';

  @override
  String runsOut(String day) {
    return 'Runs out ~$day';
  }

  @override
  String onHandPlusOrder(String qty) {
    return 'On hand + on order $qty';
  }

  @override
  String get coverBandNote =>
      'Band = summed daily p10/p90, wider than the order range above. It shows timing only.';

  @override
  String approvedQtyLine(String approved, String recommended) {
    return 'Approved $approved · recommended $recommended';
  }

  @override
  String get methodSeasonalNaive => 'Seasonal naive';

  @override
  String get methodAutoEts => 'AutoETS';

  @override
  String get methodLgbmRaw => 'LightGBM (uncalibrated)';

  @override
  String get methodLgbmBuffer => 'LightGBM + error buffer';

  @override
  String get methodLgbmConformal => 'LightGBM + conformal';

  @override
  String get metricMase => 'MASE';

  @override
  String get metricWape => 'WAPE';

  @override
  String get metricPinball => 'Pinball p90';

  @override
  String get metricCoverage => 'p90 coverage';

  @override
  String get metricInterval => 'p10–p90 coverage';

  @override
  String get metricCost => 'Simulated cost';
}
