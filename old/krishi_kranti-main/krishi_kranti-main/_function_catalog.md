## 24. File-by-File Function Catalog

> Auto-generated from active lib code.

### lib/core/doctor_categories.dart
- L92: DoctorCategory? getCategoryById(String id) {
- L101: List<SubSpecialization> getSubSpecsForCategories(List<String> categoryIds) {

### lib/core/navigation.dart
- No function declarations detected.

### lib/core/services/image_cache_service.dart
- L20: Future<void> init() async {
- L29: String _key(String b64) {
- L38: Uint8List getSync(String b64) {
- L59: Future<Uint8List> get(String b64) async {
- L86: static Uint8List _decodeBase64(String b64) => base64Decode(b64);
- L88: void _putMemory(String key, Uint8List bytes) {
- L97: void _touch(String key) {
- L102: void _writeDisk(String key, Uint8List bytes) {
- L108: void clearAll() {

### lib/core/theme/app_theme.dart
- L53: static Color statusColor(String status) {
- L70: static String statusLabel(String status) {
- L85: static String getGreeting() {
- L391: Widget build(BuildContext context) {
- L418: Widget build(BuildContext context) {
- L449: Widget build(BuildContext context) {

### lib/core/utils/sample_data_seeder.dart
- L22: static Future<int> pickAndSeed(String collection) async {

### lib/core/widgets/cached_base64_image.dart
- L27: State<CachedBase64Image> createState() => _CachedBase64ImageState();
- L34: void initState() {
- L40: void didUpdateWidget(CachedBase64Image oldWidget) {
- L47: void _loadImage() {
- L54: static void clearCache() => ImageCacheService.instance.clearAll();
- L57: Widget build(BuildContext context) {

### lib/core/widgets/optimized_appointment_card.dart
- L45: Widget build(BuildContext context) {
- L198: Widget _infoRow(IconData icon, String text) {
- L251: Widget build(BuildContext context) {

### lib/firebase_options.dart
- No function declarations detected.

### lib/main.dart
- L13: void main() async {
- L60: Widget build(BuildContext context) {

### lib/models/appointment_model.dart
- No function declarations detected.

### lib/models/user_model.dart
- L59: Map<String, dynamic> toMap() {

### lib/screens/admin/admin_ads_tab.dart
- L16: State<AdminAdsTab> createState() => _AdminAdsTabState();
- L24: Widget build(BuildContext context) {
- L291: List<QueryDocumentSnapshot> _applyFilter(List<QueryDocumentSnapshot> docs) {
- L327: Widget build(BuildContext context) {
- L378: Widget build(BuildContext context) {
- L405: Widget build(BuildContext context) {
- L438: Widget build(BuildContext context) {
- L492: String _formatDate(dynamic timestamp) {
- L504: String _timeAgo(dynamic timestamp) {
- L517: Widget build(BuildContext context) {
- L810: Widget _gradientHeader(String title, Color color) {
- L844: Future<void> _toggleActive(bool current) async {
- L850: Future<void> _deleteAd(BuildContext context) async {
- L943: Widget build(BuildContext context) {
- L990: Widget build(BuildContext context) {
- L1030: State<AdFormSheet> createState() => _AdFormSheetState();
- L1046: void initState() {
- L1060: void dispose() {
- L1067: Future<void> _pickImage() async {
- L1076: setState(() => _imageBase64 = base64Encode(bytes));
- L1079: void _removeImage() {
- L1080: setState(() => _imageBase64 = null);
- L1083: Future<void> _save() async {
- L1085: setState(() => _isSaving = true);
- L1139: Widget build(BuildContext context) {
- L1392: setState(() => _targetAudience = 'farmer'),
- L1401: setState(() => _targetAudience = 'doctor'),
- L1527: Widget build(BuildContext context) {
- L1573: Widget build(BuildContext context) {
- L1628: Widget build(BuildContext context) {

### lib/screens/admin/admin_home_screen.dart
- L26: State<AdminHomeScreen> createState() => _AdminHomeScreenState();
- L35: void initState() {
- L41: void _onTabChanged() {
- L44: setState(() => _currentTabIndex = _tabController.index);
- L49: void dispose() {
- L57: Future<void> _showManualAssignDialog(String apptId, String farmerName) async {
- L191: Future<void> _importCsv(String collection) async {
- L264: Future<void> _autoAssign(String apptId, String farmerName) async {
- L397: Future<void> _approveDoctor(String uid, String name) async {
- L428: Future<void> _rejectDoctor(String uid, String name) async {
- L489: Future<void> _deleteDoctor(String uid, String name) async {
- L531: Future<void> _dropAppointment(String apptId) async {
- L575: Future<void> _createDoctorAccount() async {
- L719: setModalState(() {
- L758: setModalState(() {
- L787: setModalState(() => isSaving = true);
- L839: setModalState(() => isSaving = false);
- L866: Future<void> _sendBroadcast() async {
- L933: Future<void> _manageForceUpdateSettings() async {
- L997: setModalState(() => enabled = v),
- L1070: setModalState(() => isSaving = true);
- L1099: setModalState(() => isSaving = false);
- L1131: Widget _overviewTab() {
- L1305: Widget _doctorsTab() {
- L1419: Widget _appointmentsTab() {
- L1511: Widget _buildApptListView(List<DocumentSnapshot> docs, String emptyMsg) {
- L1530: Widget _buildApptCard(DocumentSnapshot doc) {
- L1745: Widget build(BuildContext context) {
- L1795: Widget _productsTab() => const AdminProductsTab();
- L1796: Widget _adsTab() => const AdminAdsTab();
- L1797: Widget _newsTab() => const AdminNewsTab();
- L1799: Widget? _buildFab() {
- L1837: Future<void> _editDoctorProfile(String uid, Map<String, dynamic> data) async {
- L1871: Future<void> pickImage() async {
- L1880: setModalState(() {
- L1887: Future<void> saveProfile() async {
- L1907: setModalState(() => isSaving = true);
- L1937: setModalState(() => isSaving = false);
- L2038: setModalState(() {
- L2078: setModalState(() {
- L2135: State<_DoctorPendingTab> createState() => _DoctorPendingTabState();
- L2143: Widget build(BuildContext context) {
- L2344: Widget build(BuildContext context) {

### lib/screens/admin/admin_news_tab.dart
- L16: Widget build(BuildContext context) {
- L76: static void showCreateForm(BuildContext context) {
- L143: Widget build(BuildContext context) {
- L289: String _formatDate(Timestamp ts) {
- L304: State<NewsFormSheet> createState() => _NewsFormSheetState();
- L321: void initState() {
- L332: void dispose() {
- L339: Future<void> _pickImage() async {
- L347: setState(() => _selectedImage = File(picked.path));
- L351: Future<void> _save() async {
- L353: setState(() => _isSaving = true);
- L393: Widget build(BuildContext context) {
- L623: Widget build(BuildContext context) {

### lib/screens/admin/admin_products_tab.dart
- L33: State<AdminProductsTab> createState() => _AdminProductsTabState();
- L40: Widget build(BuildContext context) {
- L131: Widget _filterChip(String label) {
- L145: setState(() => _selectedCategory = label),
- L154: Widget _productCard(Map<String, dynamic> data, String docId) {
- L299: Future<void> _deleteProduct(String docId, String name) async {
- L347: State<ProductFormSheet> createState() => ProductFormSheetState();
- L364: void initState() {
- L379: void dispose() {
- L386: Future<void> _pickImage() async {
- L394: setState(() => _imageBase64 = base64Encode(bytes));
- L397: Future<void> _save() async {
- L399: setState(() => _isSaving = true);
- L435: Widget build(BuildContext context) {
- L551: setState(() => _selectedCategory = v!),
- L590: setState(() => _selectedUnit = v!),
- L618: setState(() => _available = v),

### lib/screens/auth/complete_profile_screen.dart
- L13: State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
- L25: void dispose() {
- L31: Future<void> _saveProfile() async {
- L33: setState(() => _isLoading = true);
- L86: Widget _roleOption(UserRole role, String label, IconData icon) {
- L125: Widget build(BuildContext context) {

### lib/screens/auth/login_screen.dart
- L13: State<LoginScreen> createState() => _LoginScreenState();
- L25: void dispose() {
- L31: Future<void> _login() async {
- L33: setState(() => _isLoading = true);
- L49: Future<void> _showForgotPasswordDialog() async {
- L183: setDialogState(() => isLoading = true);
- L188: setDialogState(() {
- L195: setDialogState(() => isLoading = false);
- L223: String _mapError(String code) {
- L241: void _showError(String message) {
- L258: Widget build(BuildContext context) {

### lib/screens/auth/otp_screen.dart
- L20: State<OTPScreen> createState() => _OTPScreenState();
- L33: void dispose() {
- L45: Future<void> _verifyOTP() async {
- L53: setState(() => _isLoading = true);
- L81: MaterialPageRoute(builder: (_) => const CompleteProfileScreen()),
- L98: Widget _buildOtpBox(int index) {
- L134: Widget build(BuildContext context) {

### lib/screens/auth/phone_login_screen.dart
- L12: State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
- L21: void dispose() {
- L26: Future<void> _sendOTP() async {
- L28: setState(() => _isLoading = true);
- L76: Widget build(BuildContext context) {

### lib/screens/auth/register_screen.dart
- L13: State<RegisterScreen> createState() => _RegisterScreenState();
- L32: void dispose() {
- L42: Future<void> _register() async {
- L44: setState(() => _isLoading = true);
- L76: String _mapAuthError(String code) {
- L87: void _showError(String msg) {
- L156: Widget build(BuildContext context) {
- L224: setState(() => _farmerType = value);
- L438: setState(() => _obscureConfirm = !_obscureConfirm),

### lib/screens/chat/chat_screen.dart
- L24: State<ChatScreen> createState() => _ChatScreenState();
- L35: void dispose() {
- L43: Future<void> _sendMessage() async {
- L47: setState(() => _isSending = true);
- L83: Future<String?> _getCurrentUserName() async {
- L93: Future<void> _openWhatsApp() async {
- L129: Future<void> _makePhoneCall() async {
- L158: Widget build(BuildContext context) {
- L381: String _formatTime(DateTime dt) {
- L415: Widget build(BuildContext context) {

### lib/screens/customer/customer_home_screen.dart
- L24: State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
- L32: void initState() {
- L37: List<Widget> _buildPages() {
- L41: setState(() {
- L47: setState(() {
- L59: Widget build(BuildContext context) {
- L166: Widget build(BuildContext context) {
- L333: Widget _categoryCard(String title, IconData icon, Color color) {
- L359: Widget _productMiniCard(BuildContext context, Map<String, dynamic> data) {
- L449: State<_CustomerMarketplace> createState() => _CustomerMarketplaceState();
- L459: void initState() {
- L465: void didUpdateWidget(covariant _CustomerMarketplace oldWidget) {
- L473: void dispose() {
- L479: void _onSearchChanged(String value) {
- L487: Widget build(BuildContext context) {
- L504: setState(() => _searchQuery = '');
- L620: Widget _filterChip(String label) {
- L648: Widget _productCard(BuildContext context, Map<String, dynamic> data) {
- L750: void _showDetail(BuildContext context, Map<String, dynamic> data) {
- L862: Widget build(BuildContext context) {
- L978: Widget _tile(String label, String value, IconData icon) {

### lib/screens/doctor/doctor_home_screen.dart
- L28: State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
- L56: TextEditingController _prescriptionController(String apptId) {
- L64: void initState() {
- L69: Future<void> _initVoicePlayer() async {
- L78: void dispose() {
- L97: setState(() => _playingApptId = null);
- L113: setState(() => _playingApptId = appt.id);
- L123: setState(() => _playingApptId = null);
- L132: Widget _voiceMessageWidget(AppointmentModel appt) {
- L183: void _openChat(AppointmentModel appt) {
- L197: Future<void> _callPhone(String phone) async {
- L219: Future<void> _openWhatsApp(String phone) async {
- L246: Future<void> _pickAndUploadDoctorPhoto() async {
- L255: setState(() => _isUploadingPhoto = true);
- L282: Future<void> _removeDoctorPhoto() async {
- L318: Future<void> _markInProgress(AppointmentModel appt) async {
- L350: Future<void> _approvePayment(AppointmentModel appt) async {
- L384: Future<void> _pickPrescriptionImage(String apptId) async {
- L392: setState(() {
- L398: void _removePrescriptionImage() {
- L399: setState(() => _selectedPrescription = null);
- L403: Future<void> _submitPrescription(AppointmentModel appt) async {
- L419: setState(() => _isUploading = true);
- L440: setState(() => _isUploading = false);
- L453: setState(() {
- L485: void _showImageDialog(String base64Image, String title) {
- L522: Widget _contactButtons(AppointmentModel appt) {
- L674: Widget _prescriptionWriteSection(AppointmentModel appt) {
- L758: setState(() => _selectedApptId = appt.id);
- L797: Widget _dashboardPage() {
- L909: Widget _appointmentsPage() {
- L972: Widget _appointmentCard(AppointmentModel appt) {
- L1095: setState(() => _expandedCompleted.remove(appt.id)),
- L1177: Widget _closedPrescriptionSection(AppointmentModel appt) {
- L1232: Widget _infoRow(IconData icon, String text) {
- L1252: Widget _profilePage() {
- L1424: setLocal(() => isSaving = true);
- L1436: setLocal(() => isEditing = false);
- L1456: setLocal(() => isSaving = false);
- L1459: setLocal(() => isEditing = true);
- L1581: Widget build(BuildContext context) {
- L1692: State<_DoctorAdBanner> createState() => _DoctorAdBannerState();
- L1700: void initState() {
- L1705: void _startAutoPlay() {
- L1721: void dispose() {
- L1727: Widget build(BuildContext context) {
- L1784: Widget build(BuildContext context) {
- L1888: void _showDetails(BuildContext context) {

### lib/screens/doctor/pending_doctor_screen.dart
- L10: Widget build(BuildContext context) {

### lib/screens/farmer/book_appointment_screen.dart
- L31: State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
- L58: void initState() {
- L66: Future<void> _initRecorder() async {
- L70: setState(() => _recorderReady = true);
- L74: void dispose() {
- L84: Future<void> _pickDateTime() async {
- L111: setState(() {
- L126: Future<void> _startRecording() async {
- L141: setState(() => _recorderReady = true);
- L153: setState(() => _recordDuration += const Duration(seconds: 1));
- L156: setState(() {
- L162: Future<void> _stopRecording() async {
- L165: setState(() {
- L171: Future<void> _togglePlayback() async {
- L175: setState(() => _isPlaying = false);
- L178: setState(() => _isPlaying = true);
- L182: void _deleteRecording() {
- L185: setState(() {
- L193: String _formatDuration(Duration d) {
- L201: Future<bool> _hasActiveAppointment(String farmerId) async {
- L216: Future<void> _submit() async {
- L262: setState(() => _isLoading = true);
- L296: setState(() => _isLoading = false);
- L324: setState(() => _isLoading = false);
- L351: setState(() => _isLoading = false);
- L404: Widget build(BuildContext context) {
- L603: setState(() => _selectedReceipt = File(picked.path));
- L668: Widget _modeTab(String mode, IconData icon, String label) {
- L675: setState(() {
- L711: Widget _voiceRecorderSection() {
- L842: Widget _recorderBox({required Widget child}) {
- L870: Widget build(BuildContext context) {

### lib/screens/farmer/category_doctors_screen.dart
- L16: Widget build(BuildContext context) {
- L200: Widget build(BuildContext context) {

### lib/screens/farmer/farmer_home_screen.dart
- L14: State<FarmerHomeScreen> createState() => FarmerHomeScreenState();
- L23: void initState() {
- L29: void dispose() {
- L34: void changeTab(int index) {
- L35: setState(() {
- L71: Widget build(BuildContext context) {

### lib/screens/farmer/tabs/appointments_tab.dart
- L21: State<FarmerAppointmentsTab> createState() => _FarmerAppointmentsTabState();
- L50: void initState() {
- L55: Future<void> _loadAppointments() async {
- L56: setState(() {
- L91: setState(() {
- L102: setState(() {
- L109: Future<void> _loadCompletedHistory() async {
- L110: setState(() => _isLoadingCompletedHistory = true);
- L128: setState(() {
- L134: setState(() => _isLoadingCompletedHistory = false);
- L140: void _openChat(AppointmentModel appt) {
- L154: Future<void> _callDoctor(String phone) async {
- L176: Future<void> _openWhatsApp(String phone) async {
- L202: Future<String> _getDoctorPhone(AppointmentModel appt) async {
- L236: Future<void> _pickReceipt(String apptId) async {
- L244: setState(() {
- L250: Future<void> _uploadReceipt(AppointmentModel appt) async {
- L269: setState(() => _isUploading = true);
- L286: setState(() => _isUploading = false);
- L299: setState(() {
- L340: void _showImageDialog(String base64Image, String title) {
- L377: Future<void> _rescheduleAppointment(AppointmentModel appt) async {
- L475: setState(() => _isRescheduling = true);
- L604: Widget _contactDoctorSection(AppointmentModel appt) {
- L738: Widget _paymentSection(AppointmentModel appt) {
- L759: Widget _prescriptionSection(AppointmentModel appt) {
- L816: Widget _appointmentCard(AppointmentModel appt) {
- L923: setState(() => _expandedCompleted.remove(appt.id)),
- L1016: Widget _infoRow(IconData icon, String text) {
- L1037: Widget build(BuildContext context) {
- L1168: setState(() => _showAllCompleted = true);
- L1171: setState(() => _showAllCompleted = false);

### lib/screens/farmer/tabs/dashboard_tab.dart
- L12: Widget build(BuildContext context) {
- L177: Widget _statCard(String title, int value, IconData icon, Color color) {
- L216: Widget _recentCard(DocumentSnapshot doc) {

### lib/screens/farmer/tabs/doctors_list_tab.dart
- L13: State<DoctorsListTab> createState() => _DoctorsListTabState();
- L21: void initState() {
- L31: void dispose() {
- L37: Widget build(BuildContext context) {
- L93: State<_DoctorsList> createState() => _DoctorsListState();
- L102: void initState() {
- L107: Future<void> _fetchDoctors() async {
- L108: setState(() {
- L124: setState(() {
- L131: setState(() {
- L140: Widget build(BuildContext context) {
- L210: Widget build(BuildContext context) {

### lib/screens/farmer/tabs/home_tab.dart
- L20: Widget build(BuildContext context) {
- L122: Widget build(BuildContext context) {
- L233: Widget build(BuildContext context) {
- L260: void _showHowToBookSheet(BuildContext context) {
- L320: void _showQRSheet(BuildContext context) {
- L407: Widget build(BuildContext context) {
- L443: Widget build(BuildContext context) {
- L523: Widget build(BuildContext context) {
- L603: State<_AdsCarousel> createState() => _AdsCarouselState();
- L613: Uint8List? _getDecodedImage(Map<String, dynamic> data) {
- L620: void initState() {
- L630: void _startAutoPlay() {
- L644: void dispose() {
- L650: Widget build(BuildContext context) {
- L700: void _showAdDetails(BuildContext context, Color themeColor) {
- L822: Widget _fallbackBanner(Color color) {
- L834: Widget build(BuildContext context) {
- L1014: Widget build(BuildContext context) {
- L1032: Widget build(BuildContext context) {

### lib/screens/farmer/tabs/market_tab.dart
- L15: State<FarmerMarketTab> createState() => _FarmerMarketTabState();
- L23: Widget build(BuildContext context) {
- L51: State<_FilteredMarketplace> createState() => _FilteredMarketplaceState();
- L61: void initState() {
- L67: void dispose() {
- L73: void _onSearchChanged(String value) {
- L81: Widget build(BuildContext context) {
- L127: setState(() => _searchQuery = '');
- L225: Widget _chip(String label) {
- L246: Widget _productCard(BuildContext context, Map<String, dynamic> data) {
- L335: void _showDetail(BuildContext context, Map<String, dynamic> data) {

### lib/screens/farmer/tabs/products_tab.dart
- L9: Widget build(BuildContext context) {

### lib/screens/farmer/tabs/profile_tab.dart
- L16: State<FarmerProfileTab> createState() => _FarmerProfileTabState();
- L34: void initState() {
- L40: void dispose() {
- L48: Future<void> _loadProfile() async {
- L49: setState(() => _isLoadingProfile = true);
- L58: setState(() {
- L67: setState(() {
- L75: String _profileTagText(Map<String, dynamic> data) {
- L87: Future<void> _pickAndUploadPhoto() async {
- L96: setState(() => _isUploadingPhoto = true);
- L125: Future<void> _removePhoto() async {
- L161: Future<void> _saveChanges() async {
- L162: setState(() => _isSaving = true);
- L170: setState(() => _isEditing = false);
- L192: Widget _buildAvatar(Map<String, dynamic> data) {
- L263: Widget build(BuildContext context) {
- L342: setState(() => _isEditing = true);

### lib/screens/temp/placeholder_home_screen.dart
- L9: Widget build(BuildContext context) {

### lib/services/auth_gate.dart
- L29: void set(String uid, String role, bool isApproved, bool isBanned) {
- L38: void clear() {
- L52: Widget build(BuildContext context) {
- L130: Widget _buildHome(String role, bool isApproved) {
- L158: Widget build(BuildContext context) {
- L254: Widget build(BuildContext context) {
- L314: Widget build(BuildContext context) {
- L365: Widget build(BuildContext context) {
- L425: MaterialPageRoute(builder: (_) => const RegisterScreen()),

### lib/services/auth_service.dart
- L104: Future<void> logout() async {
- L112: MaterialPageRoute(builder: (_) => const AuthGate()),
- L121: Future<UserModel?> fetchCurrentUserModel() async {
- L130: Future<void> sendPasswordReset(String loginId) async {
- L168: Future<String?> getRealEmailForDialog(String loginId) async {

### lib/services/firestore_cache_service.dart
- L39: void invalidate(String collection, String docId) {
- L44: void clearAll() => _cache.clear();

### lib/services/force_update_gate.dart
- L17: State<ForceUpdateGate> createState() => _ForceUpdateGateState();
- L29: void initState() {
- L34: Future<void> _checkForceUpdate() async {
- L74: setState(() {
- L90: Future<void> _openStore() async {
- L98: Widget build(BuildContext context) {

### lib/services/in_app_notification_service.dart
- L23: Future<void> start(BuildContext context) async {
- L53: void stop() {
- L64: void _watchFarmerEvents(BuildContext context, String uid) {
- L161: void _watchDoctorEvents(BuildContext context, String uid) {
- L261: void _watchAdminEvents(BuildContext context) {
- L388: State<_InAppBanner> createState() => _InAppBannerState();
- L398: void initState() {
- L427: void _dismiss() async {
- L434: void dispose() {
- L440: Widget build(BuildContext context) {

### lib/services/onesignal_service.dart
- L25: Future<void> initialize() async {
- L27: assert(() {
- L54: Future<void> setExternalUserId(String uid) async {
- L64: Future<void> clearExternalUserId() async {

### lib/widgets/dashboard_charts.dart
- L21: State<AppointmentsDonutChart> createState() => _AppointmentsDonutChartState();
- L28: Widget build(BuildContext context) {
- L45: setState(() {
- L65: List<PieChartSectionData> _showingSections() {
- L147: State<UserDemographicsBarChart> createState() => _UserDemographicsBarChartState();
- L156: Widget build(BuildContext context) {
- L200: List<BarChartGroupData> showingGroups() => [
- L209: BarChartData mainBarData() {
- L248: setState(() {
- L294: Widget getTitles(double value, TitleMeta meta) {

### lib/widgets/dashboard_widgets.dart
- L20: State<DashboardHeroBanner> createState() => _DashboardHeroBannerState();
- L28: void initState() {
- L36: void dispose() {
- L42: Widget build(BuildContext context) {
- L127: State<AnimatedStatCard> createState() => _AnimatedStatCardState();
- L137: void initState() {
- L147: void dispose() {
- L153: Widget build(BuildContext context) {
- L266: Widget build(BuildContext context) {
- L347: State<GlowingAlertBanner> createState() => _GlowingAlertBannerState();
- L356: void initState() {
- L366: void dispose() {
- L372: Widget build(BuildContext context) {

### lib/widgets/empty_state.dart
- L19: Widget build(BuildContext context) {

### lib/widgets/marketplace_bridge_panel.dart
- L21: Future<void> _openUrl(BuildContext context, String url) async {
- L35: Widget build(BuildContext context) {

### lib/widgets/news_videos_tab.dart
- L14: State<NewsVideosTab> createState() => _NewsVideosTabState();
- L28: void initState() {
- L33: Future<void> _loadFromCache() async {
- L54: setState(() {
- L60: Future<void> _refreshFromServer() async {
- L61: setState(() {
- L92: setState(() {
- L98: setState(() {
- L103: setState(() {
- L110: Future<void> _openUrl(BuildContext context, String url) async {
- L125: Widget build(BuildContext context) {
- L258: Widget build(BuildContext context) {
- L419: String _formatTime(DateTime dt) {

### lib/widgets/premium_glass_widgets.dart
- L22: State<AnimatedAmbientBackground> createState() =>
- L31: void initState() {
- L40: void dispose() {
- L46: Widget build(BuildContext context) {
- L131: Widget build(BuildContext context) {
- L200: State<NeonStatCard> createState() => _NeonStatCardState();
- L209: void initState() {
- L222: void dispose() {
- L228: Widget build(BuildContext context) {
- L323: Widget build(BuildContext context) {
- L471: State<GlassDonutChart> createState() => _GlassDonutChartState();
- L478: Widget build(BuildContext context) {
- L539: setState(() {
- L578: List<PieChartSectionData> _buildSections() {
- L582: void addSection(int value, Color color) {
- L613: Widget build(BuildContext context) {

### lib/widgets/voice_player_widget.dart
- L23: State<VoicePlayerWidget> createState() => _VoicePlayerWidgetState();
- L33: void initState() {
- L38: Future<void> _init() async {
- L54: void dispose() {
- L60: Future<void> _toggle() async {
- L65: setState(() => _isPlaying = false);
- L67: setState(() => _isPlaying = true);
- L79: Widget build(BuildContext context) {

