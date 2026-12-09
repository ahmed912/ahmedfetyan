// Paste into the Time Log sheet: Extensions > Apps Script. Deploy > New deployment > Web app,
// Execute as: Me, Who has access: Anyone. Copy the /exec link into the Timer app settings.
function doPost(e) {
  var lock = LockService.getScriptLock(); lock.waitLock(20000);
  try {
    var rows = JSON.parse(e.postData.contents).rows || [];
    var sh = SpreadsheetApp.getActive().getSheetByName('Log');
    var last = Math.max(sh.getLastRow(), 2);
    var ids = sh.getRange(2, 10, last - 1, 1).getValues().map(function (r) { return String(r[0]); });
    var colA = sh.getRange(2, 1, last - 1, 1).getValues();
    rows.forEach(function (r) {
      var i = ids.indexOf(String(r.id)), row;
      if (i >= 0) row = i + 2;
      else {
        var k = colA.findIndex(function (c) { return c[0] === '' || c[0] === null; });
        row = k >= 0 ? k + 2 : sh.getLastRow() + 1;
        if (k >= 0) colA[k][0] = 'x'; else colA.push(['x']);
        ids[row - 2] = String(r.id);
      }
      sh.getRange(row, 1, 1, 6).setValues([[r.date, r.start, r.minutes, r.area, r.what, r.done]]);
      sh.getRange(row, 10).setValue(String(r.id));
    });
    return ContentService.createTextOutput(JSON.stringify({ ok: true, n: rows.length }));
  } finally { lock.releaseLock(); }
}
