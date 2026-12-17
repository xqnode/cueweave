import { copyFile, mkdir, readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { join } from 'node:path'

const root = fileURLToPath(new URL('../', import.meta.url))
const dest = join(root,'_build/site')
await mkdir(dest,{recursive:true})
for (const file of ['index.html','mark.svg','dusk.svg','studio.css','input.mjs','app.mjs','player.mjs']) {
  await copyFile(join(root,'studio',file),join(dest,file))
}
const data = JSON.parse(await readFile(join(root,'examples/lesson.json'),'utf8'))
await writeFile(join(dest,'lesson.mjs'),'export const lesson = ' + JSON.stringify(data))
await copyFile(join(root,'_build/js/release/build/cueweave.js'),join(dest,'engine.mjs'))
await copyFile(join(root,'LICENSE'),join(dest,'LICENSE.txt'))
