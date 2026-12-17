// Assemble only the files needed by Node, without the source tree or user exports.
import { copyFile, mkdir, writeFile } from 'node:fs/promises'
import { dirname, join } from 'node:path'
const dest = process.argv[2]
if (!dest) throw Error('Usage: node tools/bundle.mjs NEW_DIRECTORY')
await mkdir(dest)
for (const rel of ['cli.mjs','package.json','studio/input.mjs','examples/lesson.json',
  'examples/locked.srt','LICENSE','_build/js/release/build/cueweave.js']) {
  const file = join(dest,rel)
  await mkdir(dirname(file),{recursive:true})
  await copyFile(rel,file)
}
await writeFile(join(dest,'README.txt'),[
  'CueWeave CLI | Node.js 24+',
  'Open a terminal in this directory. No npm install required.',
  'node cli.mjs examples/lesson.json output/demo',
  'node cli.mjs examples/locked.srt output/portrait --portrait',
  'node cli.mjs --help',
  'Choose a new output directory each time.',
  'Source, documentation and tests: https://github.com/xqnode/cueweave',
  'MIT | Codex-assisted implementation and tests.',
].join('\n') + '\n')
