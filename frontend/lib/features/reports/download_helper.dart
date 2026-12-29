// Fetches a report PDF with the signed-in client and hands it to the student:
// a download in the browser, the share sheet on a phone.

import '../../core/network/api_client.dart';
import '../../shared/save_pdf.dart';

Future<void> downloadReport({
  required ApiClient api,
  required String reportId,
  String? filename,
}) async {
  final bytes = await api.fetchBytes('/reports/$reportId/download');
  await savePdf(bytes, filename ?? 'careeriq-report.pdf');
}
