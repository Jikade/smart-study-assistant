// Ngày tháng và câu chữ có sẵn của Material bằng tiếng Việt (bộ chọn ngày, nút quay lại,
// menu sao chép). Viết tay để không phải thêm package flutter_localizations.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Từ thứ hai, khớp với DateTime.weekday - 1.
const weekdayNames = [
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ Nhật',
];

String weekdayOf(DateTime d) => weekdayNames[d.weekday - 1];

/// Dạng YYYY-MM-DD theo giờ máy, như API nhận và trả.
String isoDay(DateTime d) =>
    '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

/// Số ngày trên lịch từ [from] tới [to], không phụ thuộc giờ trong ngày.
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;

class ViMaterialLocalizations extends DefaultMaterialLocalizations {
  const ViMaterialLocalizations();
  static const LocalizationsDelegate<MaterialLocalizations> delegate =
      _ViDelegate();

  static String _two(int n) => '$n'.padLeft(2, '0');

  @override
  String formatCompactDate(DateTime date) =>
      '${_two(date.day)}/${_two(date.month)}/${'${date.year}'.padLeft(4, '0')}';
  @override
  String formatShortDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year}';
  @override
  String formatMediumDate(DateTime date) =>
      '${weekdayOf(date)}, ${date.day}/${date.month}';
  @override
  String formatFullDate(DateTime date) =>
      '${weekdayOf(date)}, ngày ${date.day} tháng ${date.month} năm ${date.year}';
  @override
  String formatMonthYear(DateTime date) => 'Tháng ${date.month}, ${date.year}';
  @override
  String formatShortMonthDay(DateTime date) => '${date.day}/${date.month}';

  /// Bản gốc đọc theo tháng/ngày/năm nên đổi chỗ hai phần đầu.
  @override
  DateTime? parseCompactDate(String? inputString) {
    final parts = inputString?.split('/') ?? const [];
    return parts.length == 3
        ? super.parseCompactDate('${parts[1]}/${parts[0]}/${parts[2]}')
        : null;
  }

  @override
  List<String> get narrowWeekdays =>
      const ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];
  @override
  int get firstDayOfWeekIndex => 1;
  @override
  String get dateHelpText => 'dd/mm/yyyy';
  @override
  String get datePickerHelpText => 'Chọn ngày';
  @override
  String get dateInputLabel => 'Nhập ngày';
  @override
  String get selectYearSemanticsLabel => 'Chọn năm';
  @override
  String get unspecifiedDate => 'Ngày';
  @override
  String get invalidDateFormatLabel => 'Nhập theo dạng ngày/tháng/năm.';
  @override
  String get dateOutOfRangeLabel => 'Ngày này không chọn được.';
  @override
  String get calendarModeButtonLabel => 'Chọn trên lịch';
  @override
  String get inputDateModeButtonLabel => 'Nhập bằng bàn phím';
  @override
  String get nextMonthTooltip => 'Tháng sau';
  @override
  String get previousMonthTooltip => 'Tháng trước';
  @override
  String get currentDateLabel => 'Hôm nay';
  @override
  String get selectedDateLabel => 'Đang chọn';

  @override
  String get okButtonLabel => 'Chọn';
  @override
  String get cancelButtonLabel => 'Hủy';
  @override
  String get closeButtonLabel => 'Đóng';
  @override
  String get closeButtonTooltip => 'Đóng';
  @override
  String get backButtonTooltip => 'Quay lại';
  @override
  String get deleteButtonTooltip => 'Xóa';
  @override
  String get moreButtonTooltip => 'Thêm';
  @override
  String get showMenuTooltip => 'Mở menu';
  @override
  String get copyButtonLabel => 'Sao chép';
  @override
  String get cutButtonLabel => 'Cắt';
  @override
  String get pasteButtonLabel => 'Dán';
  @override
  String get selectAllButtonLabel => 'Chọn tất cả';
  @override
  String get lookUpButtonLabel => 'Tra cứu';
  @override
  String get searchWebButtonLabel => 'Tìm trên web';
  @override
  String get shareButtonLabel => 'Chia sẻ';
  @override
  String get scanTextButtonLabel => 'Quét chữ';

  // Chỉ trình đọc màn hình đọc tới
  @override
  String get dialogLabel => 'Hộp thoại';
  @override
  String get alertDialogLabel => 'Hộp thông báo';
  @override
  String get popupMenuLabel => 'Menu';
  @override
  String get scrimLabel => 'Lớp phủ';
  @override
  String get bottomSheetLabel => 'Bảng dưới';
  @override
  String scrimOnTapHint(String modalRouteContentName) =>
      'Đóng $modalRouteContentName';
  @override
  String get modalBarrierDismissLabel => 'Đóng';
  @override
  String get menuDismissLabel => 'Đóng menu';
  @override
  String get refreshIndicatorSemanticLabel => 'Tải lại';
  @override
  String tabLabel({required int tabIndex, required int tabCount}) =>
      'Thẻ $tabIndex trên $tabCount';
  @override
  String remainingTextFieldCharacterCount(int remaining) =>
      'Còn $remaining ký tự';
}

class _ViDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _ViDelegate();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const ViMaterialLocalizations());
  @override
  bool shouldReload(_ViDelegate old) => false;
}
