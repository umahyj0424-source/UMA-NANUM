/**
 * 굿즈 교환·나눔 보드용 Google Apps Script
 *
 * 1) Google Sheets 첫 행에 아래 헤더를 넣으세요.
 * id, createdAt, nickname, title, status, tradeMethod, haveText, wantText, tags, location, contactType, contactLink, imageUrl, note
 *
 * 2) SHEET_ID를 본인 스프레드시트 ID로 바꾸세요.
 * 예: https://docs.google.com/spreadsheets/d/여기가_SHEET_ID/edit
 *
 * 3) 시트 이름은 기본값 Posts입니다.
 */

const SHEET_ID = "여기에_구글시트_ID를_넣으세요";
const SHEET_NAME = "Posts";

// 공개 등록만 받을 거면 빈 문자열로 두세요.
// 스팸 방지용 간단 키를 쓰고 싶으면 "my-secret-key"처럼 넣고, HTML 설정 탭에도 같은 값을 넣으세요.
const ADMIN_KEY = "";

const HEADERS = [
  "id",
  "createdAt",
  "nickname",
  "title",
  "status",
  "tradeMethod",
  "haveText",
  "wantText",
  "tags",
  "location",
  "contactType",
  "contactLink",
  "imageUrl",
  "note"
];

function getSheet_() {
  const ss = SpreadsheetApp.openById(SHEET_ID);
  let sheet = ss.getSheetByName(SHEET_NAME);
  if (!sheet) sheet = ss.insertSheet(SHEET_NAME);

  const firstRow = sheet.getRange(1, 1, 1, HEADERS.length).getValues()[0];
  const hasHeader = firstRow.some(String);
  if (!hasHeader) {
    sheet.getRange(1, 1, 1, HEADERS.length).setValues([HEADERS]);
    sheet.setFrozenRows(1);
  }
  return sheet;
}

function doGet(e) {
  // 간단 상태 확인용
  return json_({
    ok: true,
    message: "Goods trade board Apps Script is running.",
    sheetName: SHEET_NAME
  });
}

function doPost(e) {
  try {
    const p = e.parameter || {};

    if (ADMIN_KEY && p.adminKey !== ADMIN_KEY) {
      return json_({ ok: false, error: "Invalid adminKey" });
    }

    const action = p.action || "create";
    if (action !== "create") {
      return json_({ ok: false, error: "Unsupported action" });
    }

    const lock = LockService.getScriptLock();
    lock.waitLock(5000);

    const sheet = getSheet_();
    const rowObj = {
      id: clean_(p.id) || "post_" + Date.now(),
      createdAt: clean_(p.createdAt) || new Date().toISOString(),
      nickname: clean_(p.nickname),
      title: clean_(p.title),
      status: clean_(p.status) || "교환중",
      tradeMethod: clean_(p.tradeMethod) || "교환",
      haveText: clean_(p.haveText),
      wantText: clean_(p.wantText),
      tags: clean_(p.tags),
      location: clean_(p.location),
      contactType: clean_(p.contactType) || "dc",
      contactLink: clean_(p.contactLink),
      imageUrl: clean_(p.imageUrl),
      note: clean_(p.note)
    };

    if (!rowObj.nickname || !rowObj.title || !rowObj.haveText || !rowObj.wantText || !rowObj.contactLink) {
      lock.releaseLock();
      return json_({ ok: false, error: "Missing required fields" });
    }

    if (!/^https?:\/\//i.test(rowObj.contactLink)) {
      lock.releaseLock();
      return json_({ ok: false, error: "Invalid contactLink" });
    }

    const row = HEADERS.map(h => rowObj[h] || "");
    sheet.appendRow(row);
    lock.releaseLock();

    return json_({ ok: true, id: rowObj.id });
  } catch (err) {
    return json_({ ok: false, error: String(err) });
  }
}

function clean_(v) {
  return String(v || "")
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/g, "")
    .trim();
}

function json_(obj) {
  return ContentService
    .createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}
