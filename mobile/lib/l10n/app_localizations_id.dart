// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get appTitle => 'ParLine';

  @override
  String get demoDisclosure =>
      'Data demo — simulasi untuk jaringan toko fiktif, bukan hasil bisnis nyata.';

  @override
  String get demoAccountsDisclosure => 'Akun demo · data simulasi untuk jaringan ritel fiktif.';

  @override
  String get demoChip => 'Demo';

  @override
  String get mockModeLabel => 'Mode demo/offline';

  @override
  String get mockModeHelper => 'Memakai data contoh bawaan. Tanpa server.';

  @override
  String get signInTitle => 'Masuk ke ParLine';

  @override
  String get loginTagline => 'Hitung stok tanpa sinyal, dengan saran restock yang terkalibrasi.';

  @override
  String get demoRole => 'Peran demo';

  @override
  String get roleStaff => 'Staf cabang';

  @override
  String get roleManager => 'Manajer area';

  @override
  String get username => 'Nama pengguna';

  @override
  String get password => 'Kata sandi';

  @override
  String get showPassword => 'Tampilkan kata sandi';

  @override
  String get hidePassword => 'Sembunyikan kata sandi';

  @override
  String get signIn => 'Masuk';

  @override
  String get signingIn => 'Sedang masuk…';

  @override
  String get usernameRequired => 'Masukkan nama pengguna.';

  @override
  String get passwordRequired => 'Masukkan kata sandi.';

  @override
  String get errorInvalidCredentials => 'Nama pengguna atau kata sandi salah.';

  @override
  String get errorServerUnreachable =>
      'Server tidak dapat dihubungi. Aktifkan mode demo untuk mencoba dengan data contoh.';

  @override
  String get useMockMode => 'Pakai mode demo';

  @override
  String get navHome => 'Beranda';

  @override
  String get navInventory => 'Stok';

  @override
  String get navScan => 'Pindai';

  @override
  String get navOutbox => 'Antrean';

  @override
  String get navSettings => 'Pengaturan';

  @override
  String navBadge(int count) {
    return '$count menunggu';
  }

  @override
  String get navOverview => 'Ringkasan';

  @override
  String get navOrders => 'Pesanan';

  @override
  String get navAccuracy => 'Akurasi';

  @override
  String get statusCritical => 'Kritis';

  @override
  String get statusLow => 'Menipis';

  @override
  String get statusHealthy => 'Aman';

  @override
  String get statusOverstock => 'Stok berlebih';

  @override
  String get statusExpiry => 'Risiko kedaluwarsa';

  @override
  String get statusPending => 'Menunggu sinkron';

  @override
  String get statusConflict => 'Perlu ditinjau';

  @override
  String get statusSynced => 'Tersinkron';

  @override
  String get statusFailed => 'Gagal · mencoba lagi';

  @override
  String get statusSyncing => 'Menyinkronkan…';

  @override
  String get statusDraft => 'Draf';

  @override
  String get statusApproved => 'Disetujui';

  @override
  String get statusRejected => 'Ditolak';

  @override
  String get reasonOutOfStock => 'Stok habis';

  @override
  String get reasonCoverBelowLeadTime => 'Habis sebelum pengiriman berikutnya';

  @override
  String get reasonCoverBelowSafety => 'Di bawah stok pengaman';

  @override
  String get reasonSellThrough => 'Tidak terjual sebelum kedaluwarsa';

  @override
  String get reasonExpiringSoon => 'Kedaluwarsa dalam 48 jam';

  @override
  String get reasonExcessCover => 'Stok untuk lebih dari 45 hari';

  @override
  String get reasonOk => 'Dalam target';

  @override
  String offlineBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hitungan dalam antrean',
      zero: 'tidak ada antrean',
    );
    return 'Anda offline · $_temp0';
  }

  @override
  String get syncNow => 'Sinkronkan sekarang';

  @override
  String get syncNowShort => 'Sinkronkan';

  @override
  String get syncWhenOnline => 'Sinkron saat online';

  @override
  String pillPending(int count) {
    return '$count menunggu';
  }

  @override
  String pillConflict(int count) {
    return '$count ditinjau';
  }

  @override
  String pillFailed(int count) {
    return '$count gagal';
  }

  @override
  String get kpiExpiring => 'Kedaluwarsa ≤ 48 jam';

  @override
  String get welcomeBack => 'Selamat datang';

  @override
  String get needsAttention => 'Perlu perhatian';

  @override
  String ofItems(int total) {
    return 'dari $total item';
  }

  @override
  String healthyShare(int count, String percent) {
    return '$count item aman ($percent)';
  }

  @override
  String asOfDate(String date) {
    return 'Per $date';
  }

  @override
  String get seeAll => 'Lihat semua';

  @override
  String get mostUrgent => 'Paling mendesak';

  @override
  String get homeEmpty => 'Semua stok aman. Tidak ada yang mendesak di sif ini.';

  @override
  String get viewInventory => 'Lihat stok';

  @override
  String conflictBanner(int count) {
    return '$count hitungan perlu ditinjau';
  }

  @override
  String get review => 'Tinjau';

  @override
  String savedDataFrom(String time) {
    return 'Menampilkan data tersimpan dari $time';
  }

  @override
  String couldNotRefresh(String time) {
    return 'Gagal memuat ulang. Menampilkan data dari $time.';
  }

  @override
  String get tryAgain => 'Coba lagi';

  @override
  String get loadFailedTitle => 'Layar ini gagal dimuat';

  @override
  String get searchHint => 'Cari nama atau SKU';

  @override
  String get scanBarcode => 'Pindai barcode';

  @override
  String get filterAll => 'Semua';

  @override
  String get sortBy => 'Urutkan';

  @override
  String get sortUrgency => 'Paling mendesak';

  @override
  String get sortName => 'Nama';

  @override
  String get sortCover => 'Hari ketersediaan';

  @override
  String noMatch(String query) {
    return 'Tidak ada item yang cocok dengan \'$query\'. Periksa ejaan atau pindai barcode.';
  }

  @override
  String get clearSearch => 'Hapus pencarian';

  @override
  String noItemsForStatus(String status) {
    return 'Tidak ada item berstatus $status saat ini.';
  }

  @override
  String get onHand => 'Stok tersedia';

  @override
  String get countAction => 'Hitung';

  @override
  String daysOfCover(String days) {
    return 'cukup $days hari';
  }

  @override
  String expiresOn(String date) {
    return 'kdl. $date';
  }

  @override
  String expiringQty(String qty) {
    return '$qty kedaluwarsa ≤ 48 jam';
  }

  @override
  String localQty(String qty) {
    return 'Dihitung $qty di ponsel ini';
  }

  @override
  String systemQty(String qty, String unit, String version) {
    return 'Sistem: $qty $unit · v$version';
  }

  @override
  String get countedQty => 'Jumlah dihitung';

  @override
  String get decrease => 'Kurangi';

  @override
  String get increase => 'Tambah';

  @override
  String get note => 'Catatan (opsional)';

  @override
  String get saveCount => 'Simpan hitungan';

  @override
  String get savedLocally => 'Tersimpan di ponsel · akan disinkronkan';

  @override
  String get undo => 'Batalkan';

  @override
  String get qtyInvalid => 'Masukkan bilangan bulat 0–9.999.';

  @override
  String qtyMuchLower(String expected) {
    return 'Jauh lebih rendah dari perkiraan (~$expected). Periksa lagi?';
  }

  @override
  String qtyMuchHigher(String expected) {
    return 'Jauh lebih tinggi dari perkiraan (~$expected). Periksa lagi?';
  }

  @override
  String get earlierConflict => 'Hitungan sebelumnya untuk item ini perlu ditinjau.';

  @override
  String get scanInstruction => 'Arahkan ke barcode';

  @override
  String get startingCamera => 'Menyalakan kamera…';

  @override
  String get searchInstead => 'Cari saja';

  @override
  String get torch => 'Senter';

  @override
  String get cameraDenied => 'Akses kamera mati. Anda tetap bisa mencari nama atau SKU.';

  @override
  String get cameraUnavailable =>
      'Kamera tidak tersedia di perangkat ini. Cari berdasarkan nama atau SKU.';

  @override
  String unknownBarcode(String code) {
    return 'Tidak ada item dengan barcode $code';
  }

  @override
  String get searchByName => 'Cari berdasarkan nama';

  @override
  String get matchedFromCache => 'Dicocokkan dari data tersimpan';

  @override
  String outboxSummary(int pending, int conflicts) {
    return '$pending menunggu · $conflicts perlu ditinjau';
  }

  @override
  String lastSync(String time) {
    return 'Sinkron terakhir $time';
  }

  @override
  String get neverSynced => 'Belum pernah sinkron';

  @override
  String get outboxEmpty =>
      'Semua sudah tersinkron. Hitungan yang disimpan saat offline menunggu di sini.';

  @override
  String get offlineWillSync => 'Offline · akan sinkron otomatis saat online kembali';

  @override
  String retryIn(String seconds) {
    return 'coba lagi dalam $seconds dtk';
  }

  @override
  String attempts(int count) {
    return '$count percobaan';
  }

  @override
  String countedAt(String qty, String time) {
    return 'Dihitung $qty · $time';
  }

  @override
  String get conflictTitle => 'Item ini berubah saat Anda offline';

  @override
  String get yourCount => 'Hitungan Anda';

  @override
  String get serverCount => 'Server';

  @override
  String yourCountDetail(String qty, String time) {
    return '$qty · $time di ponsel ini';
  }

  @override
  String serverCountDetail(String qty, String user) {
    return '$qty · diperbarui oleh $user';
  }

  @override
  String keepMine(String qty) {
    return 'Pakai hitungan saya ($qty)';
  }

  @override
  String useServer(String qty) {
    return 'Pakai hitungan server ($qty)';
  }

  @override
  String get conflictHelp =>
      'Pakai hitungan Anda jika baru saja menghitung. Pakai hitungan server jika ada yang menghitung ulang setelah Anda.';

  @override
  String get resolvedKeepMine => 'Hitungan Anda akan dikirim ulang.';

  @override
  String get resolvedUseServer => 'Hitungan server dipakai.';

  @override
  String get settingsTitle => 'Pengaturan';

  @override
  String get language => 'Bahasa';

  @override
  String get languageChanged => 'Bahasa diganti ke Bahasa Indonesia';

  @override
  String get dataMode => 'Data';

  @override
  String get dataModeLive => 'API langsung';

  @override
  String get dataModeMock => 'Data demo';

  @override
  String get dataModeHelp => 'Mengganti mode data akan mengeluarkan Anda.';

  @override
  String get syncLog => 'Log sinkron';

  @override
  String get about => 'Tentang & penafian data';

  @override
  String get account => 'Akun';

  @override
  String get signOut => 'Keluar';

  @override
  String signOutUnsynced(int count) {
    return '$count hitungan belum tersinkron. Tetap keluar? Hitungan tetap tersimpan di ponsel ini.';
  }

  @override
  String get cancel => 'Batal';

  @override
  String get signOutAnyway => 'Tetap keluar';

  @override
  String get syncLogEmpty => 'Belum ada percobaan sinkron.';

  @override
  String get triggerManual => 'Manual';

  @override
  String get triggerAuto => 'Otomatis';

  @override
  String get triggerReconnect => 'Online kembali';

  @override
  String syncLogEntry(int sent, int accepted, int duplicate, int conflict) {
    return '$sent dikirim · $accepted diterima · $duplicate duplikat · $conflict konflik';
  }

  @override
  String get aboutDataTitle => 'Data simulasi';

  @override
  String get datasetId => 'Dataset';

  @override
  String get dataWindow => 'Riwayat';

  @override
  String get businessDate => 'Tanggal bisnis';

  @override
  String get randomSeed => 'Seed acak';

  @override
  String get generator => 'Generator';

  @override
  String get modelTitle => 'Model prakiraan';

  @override
  String get metricsSource => 'Metrik berasal dari metrics.json yang dibuat oleh forecasting.py.';

  @override
  String get usabilityStatus => 'Uji kegunaan: [TO_BE_MEASURED]';

  @override
  String get licenses => 'Lisensi sumber terbuka';

  @override
  String overviewSummary(String amount, int count) {
    return '$amount berisiko di $count cabang hari ini (simulasi)';
  }

  @override
  String get moneyAtRisk => 'Nilai berisiko';

  @override
  String riskAcrossBranches(int count) {
    return 'berisiko di $count cabang hari ini (simulasi)';
  }

  @override
  String draftsToReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count draft perlu ditinjau',
      zero: 'Tidak ada draft untuk ditinjau',
    );
    return '$_temp0';
  }

  @override
  String criticalItems(int count) {
    return '$count item kritis';
  }

  @override
  String get branchesTitle => 'Cabang';

  @override
  String get riskStockout => 'Risiko kehabisan';

  @override
  String get riskNone => 'Tanpa risiko';

  @override
  String openDrafts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count draf terbuka',
      zero: 'Tidak ada draf',
    );
    return '$_temp0';
  }

  @override
  String lastCount(String time) {
    return 'Hitung terakhir $time';
  }

  @override
  String get noCountYet => 'Belum ada hitungan';

  @override
  String get overviewEmpty => 'Tidak ada pengecualian di cabang Anda hari ini.';

  @override
  String offlineReadOnly(String time) {
    return 'Offline · menampilkan data dari $time';
  }

  @override
  String get stockoutRate => 'Tingkat kehabisan';

  @override
  String get wasteCost => 'Biaya waste';

  @override
  String get lostSales => 'Perkiraan penjualan hilang';

  @override
  String get last28Days => '28 hari terakhir';

  @override
  String get createDraft => 'Buat draf PO';

  @override
  String reviewDraft(String id) {
    return 'Tinjau draf PO-$id';
  }

  @override
  String branchEmpty(String branch) {
    return 'Tidak ada pengecualian di $branch.';
  }

  @override
  String get needsConnection => 'Sambungkan internet untuk membuat atau memutuskan pesanan.';

  @override
  String draftCreated(String id) {
    return 'Draf PO-$id dibuat';
  }

  @override
  String get nothingToOrder => 'Tidak ada yang perlu dipesan: stok saat ini cukup.';

  @override
  String orderQty(String qty, String unit) {
    return 'Pesan $qty $unit';
  }

  @override
  String likelyNeed(String low, String high, String days) {
    return 'kemungkinan butuh $low–$high selama $days hari';
  }

  @override
  String costLine(String stockout, String waste) {
    return 'Perk. risiko kehabisan $stockout · risiko waste $waste';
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
    return '$days hari ke depan: sekitar $p50 diperkirakan, kemungkinan antara $p10 dan $p90. Stok saat ini $onHand cukup sekitar $cover hari.';
  }

  @override
  String get viewDaily => 'Permintaan harian';

  @override
  String get viewCover => 'Ketersediaan stok';

  @override
  String get showAsList => 'Tampilkan daftar';

  @override
  String get showChart => 'Tampilkan grafik';

  @override
  String get legendActual => 'Penjualan aktual';

  @override
  String get legendSoldOut => 'Habis — permintaan sebenarnya lebih tinggi';

  @override
  String get legendP50 => 'Perkiraan (p50)';

  @override
  String get legendRange => 'Rentang kemungkinan (p10–p90)';

  @override
  String get today => 'Hari ini';

  @override
  String onHandLine(String qty) {
    return 'Stok $qty';
  }

  @override
  String get cumulativeDemand => 'Permintaan kumulatif';

  @override
  String get whyThisNumber => 'Mengapa angka ini?';

  @override
  String get howCalculated => 'Cara menghitung';

  @override
  String get howCalculatedBody =>
      'Model memprakirakan kuantil permintaan harian. Langkah kalibrasi, dipasang pada minggu-minggu terakhir yang tidak dipakai untuk melatih model, menyesuaikan rentang agar p90 terlampaui sekitar 1 dari 10 hari. Pesanan menutup permintaan sejak hari pengiriman untuk horizon dan tingkat layanan yang dipilih, dikurangi stok tersedia dan stok dalam pesanan. Untuk barang mudah rusak, jumlahnya dibatasi sesuai yang bisa terjual sebelum kedaluwarsa.';

  @override
  String coverageFootnote(String coverage) {
    return 'Rentang = p10–p90 terkalibrasi. Cakupan p90 backtest: $coverage (data simulasi).';
  }

  @override
  String get coverageUnavailable => 'Cakupan backtest belum tersedia.';

  @override
  String get noOrderNeeded => 'Tidak perlu pesan. Stok saat ini cukup untuk perkiraan permintaan.';

  @override
  String get forecastsNotReady => 'Prakiraan belum siap.';

  @override
  String get wasteCapApplied => 'Batas umur simpan diterapkan';

  @override
  String get recommendedOrder => 'Rekomendasi pesanan';

  @override
  String get date => 'Tanggal';

  @override
  String ordersDrafts(int count) {
    return 'Draf ($count)';
  }

  @override
  String get ordersDecided => 'Diputuskan';

  @override
  String get ordersEmpty => 'Tidak ada draf untuk ditinjau.';

  @override
  String get ordersDecidedEmpty => 'Belum ada pesanan yang diputuskan.';

  @override
  String poTitle(String id) {
    return 'PO-$id';
  }

  @override
  String poItems(int count) {
    return '$count item';
  }

  @override
  String poValue(String value) {
    return 'Rekomendasi $value';
  }

  @override
  String poHeader(String branch, String days, String level) {
    return '$branch · cakupan $days hari · tingkat layanan $level';
  }

  @override
  String createdBy(String user, String time) {
    return 'Dibuat oleh $user · $time';
  }

  @override
  String decidedBy(String user, String time) {
    return 'Diputuskan oleh $user · $time';
  }

  @override
  String changedFrom(String qty) {
    return 'Diubah dari $qty';
  }

  @override
  String likelyRange(String low, String high) {
    return 'kemungkinan $low–$high';
  }

  @override
  String get approveOrder => 'Setujui pesanan';

  @override
  String get rejectOrder => 'Tolak pesanan';

  @override
  String get reject => 'Tolak';

  @override
  String saveChanges(int count) {
    return 'Simpan perubahan ($count)';
  }

  @override
  String get discard => 'Buang';

  @override
  String get decisionsOffline =>
      'Sambungkan internet untuk memutuskan pesanan. Keputusan tidak diantrekan saat offline agar dua manajer tidak menyetujui pesanan yang sama dua kali.';

  @override
  String get alreadyDecided => 'Pesanan ini sudah diputuskan.';

  @override
  String get approvedSnack => 'Pesanan disetujui';

  @override
  String get rejectedSnack => 'Pesanan ditolak';

  @override
  String get modifiedSnack => 'Perubahan disimpan dan pesanan disetujui';

  @override
  String decisionReason(String reason) {
    return 'Alasan: $reason';
  }

  @override
  String get reasonTitleModify => 'Mengapa Anda mengubah pesanan ini?';

  @override
  String get reasonTitleReject => 'Mengapa Anda menolak pesanan ini?';

  @override
  String get chipPromotion => 'Promosi terencana';

  @override
  String get chipSupplier => 'Pasokan pemasok kurang';

  @override
  String get chipEvent => 'Acara atau penutupan cabang';

  @override
  String get chipStorage => 'Batas gudang';

  @override
  String get chipForecast => 'Prakiraan tampak salah';

  @override
  String get reasonField => 'Alasan (wajib)';

  @override
  String get reasonRequired => 'Tambahkan alasan agar tim tahu mengapa ini berubah.';

  @override
  String get reasonTooLong => 'Alasan maksimal 500 karakter.';

  @override
  String get auditNote => 'Alasan ini disimpan di log audit dengan nama Anda.';

  @override
  String get accuracyIntro =>
      'Seberapa sering permintaan nyata tetap di bawah angka p90 \'aman\' dalam pengujian lalu. Target: 90 %.';

  @override
  String get coverageTitle => 'Cakupan p90 per metode';

  @override
  String get target90 => 'Target 90 %';

  @override
  String get metricsTable => 'Metrik per metode';

  @override
  String get metricModel => 'Metode';

  @override
  String get backtestDesign => 'Desain backtest';

  @override
  String get evaluatedOnSimulated => 'Dievaluasi dengan data simulasi untuk jaringan fiktif.';

  @override
  String get whyCalibration => 'Mengapa kalibrasi penting';

  @override
  String get whyCalibrationBody =>
      'Rentang yang belum dikalibrasi bisa tampak wajar namun terlampaui jauh lebih sering dari janjinya. Kalibrasi konformal mengukur galat nyata model pada minggu-minggu terakhir yang tidak dipakai untuk pelatihan, lalu menggeser rentang hingga p90 terpenuhi sekitar 9 dari 10 hari.';

  @override
  String get metricsUnavailable =>
      'Metrik model belum tersedia. Jalankan forecasting.py untuk membuatnya.';

  @override
  String generatedAt(String time) {
    return 'Dibuat $time';
  }

  @override
  String get errorGeneric => 'Terjadi kesalahan. Coba lagi.';

  @override
  String get errorNetwork => 'Server tidak dapat dihubungi. Periksa koneksi lalu coba lagi.';

  @override
  String get errorSessionExpired => 'Sesi Anda berakhir. Silakan masuk lagi.';

  @override
  String units(String qty, String unit) {
    return '$qty $unit';
  }

  @override
  String branchAndSku(String branch, String sku) {
    return '$branch · $sku';
  }

  @override
  String get categoryBakery => 'Roti & kue';

  @override
  String get categoryBeverages => 'Minuman';

  @override
  String get categoryChilledDairy => 'Dingin & susu';

  @override
  String get categoryHousehold => 'Rumah tangga';

  @override
  String get categoryPantry => 'Bahan pokok';

  @override
  String get categoryReadyMeals => 'Makanan siap saji';

  @override
  String get categorySnacks => 'Camilan';

  @override
  String get tomorrow => 'Besok';

  @override
  String get expiryEmpty => 'Tidak ada yang kedaluwarsa dalam 48 jam ke depan.';

  @override
  String get undoTooLate => 'Sudah terkirim. Hitung ulang barang ini untuk memperbaikinya.';

  @override
  String get statusResolved => 'Selesai';

  @override
  String get retryNow => 'Coba lagi sekarang';

  @override
  String get simulateOffline => 'Simulasikan offline';

  @override
  String get simulateOfflineHelp =>
      'Memblokir semua permintaan agar Anda bisa menguji outbox dan data tersimpan.';

  @override
  String get usabilityTitle => 'Riset kegunaan';

  @override
  String get sourceLabel => 'Sumber';

  @override
  String runsOut(String day) {
    return 'Habis ~$day';
  }

  @override
  String onHandPlusOrder(String qty) {
    return 'Stok + dipesan $qty';
  }

  @override
  String get coverBandNote =>
      'Pita = jumlah p10/p90 harian, lebih lebar dari rentang pesanan di atas. Hanya menunjukkan waktu.';

  @override
  String approvedQtyLine(String approved, String recommended) {
    return 'Disetujui $approved · rekomendasi $recommended';
  }

  @override
  String get methodSeasonalNaive => 'Naive musiman';

  @override
  String get methodAutoEts => 'AutoETS';

  @override
  String get methodLgbmRaw => 'LightGBM (tanpa kalibrasi)';

  @override
  String get methodLgbmBuffer => 'LightGBM + buffer galat';

  @override
  String get methodLgbmConformal => 'LightGBM + conformal';

  @override
  String get metricMase => 'MASE';

  @override
  String get metricWape => 'WAPE';

  @override
  String get metricPinball => 'Pinball p90';

  @override
  String get metricCoverage => 'Cakupan p90';

  @override
  String get metricInterval => 'Cakupan p10–p90';

  @override
  String get metricCost => 'Biaya simulasi';
}
