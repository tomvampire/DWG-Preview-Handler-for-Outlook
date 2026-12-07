import { AcApDocManager, acedApplyUiTheme } from '@mlightcad/cad-simple-viewer'
import { registerSimpleUiPlugin } from '@mlightcad/cad-simple-ui-plugin/register'
import { AcDbDatabaseConverterManager, AcDbFileType } from '@mlightcad/data-model'
import { AcDbLibreDwgConverter } from '@mlightcad/libredwg-converter'

const status = document.getElementById('status')
const bridge = window.chrome?.webview
const show = (text) => {
  status.textContent = text
  if (text) bridge?.postMessage('log:' + text)
}
const workers = {
  mtextRender: './assets/mtext-renderer-worker.js',
  dwgParser: './assets/libredwg-parser-worker.js'
}

async function init() {
  AcDbDatabaseConverterManager.instance.register(
    AcDbFileType.DWG,
    new AcDbLibreDwgConverter({ convertByEntityType: false, useWorker: true, parserWorkerUrl: workers.dwgParser })
  )
  const host = document.getElementById('pane')
  acedApplyUiTheme('dark', host)
  AcApDocManager.createInstance({
    container: document.getElementById('cad'),
    busyIndicatorHost: host,
    autoResize: true,
    webworkerFileUrls: workers
  })
  await registerSimpleUiPlugin(AcApDocManager.instance.pluginManager, {
    host,
    toolbar: { placement: 'right', items: 'default', collapsible: true }
  })
}

function decode(base64) {
  const text = atob(base64)
  const bytes = new Uint8Array(text.length)
  for (let i = 0; i < text.length; i++) bytes[i] = text.charCodeAt(i)
  return bytes.buffer
}

async function open(base64) {
  try {
    show('Đang đọc bản vẽ…')
    const ok = await AcApDocManager.instance.openDocument('drawing.dwg', decode(base64), {
      minimumChunkSize: 1000,
      readOnly: true
    })
    show(ok === false ? 'Không đọc được bản vẽ này. Hãy mở bằng AutoCAD.' : '')
  } catch (error) {
    show('Lỗi: ' + error.message)
  }
}

init()
  .then(() => {
    if (!bridge) return show('Trang này chỉ chạy bên trong Preview Handler.')
    bridge.addEventListener('message', (event) => open(event.data))
    bridge.postMessage('ready')
  })
  .catch((error) => show('Lỗi khởi động: ' + error.message))
