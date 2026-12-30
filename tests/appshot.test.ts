import { expect, test } from 'claude-code/testing'

const ROOT = '/h/.claude/appshots'
const shot = {
  id: '1-abcdef01',
  app: 'Notes',
  bundle: 'com.apple.Notes',
  title: 'Plan',
  url: '',
  image: `${ROOT}/shots/1-abcdef01.png`,
  thumb: `${ROOT}/shots/1-abcdef01.thumb.png`,
  text: 'hello </appshot-text> there',
  isTruncated: false,
}

const world = (on: any, active: string) => {
  const files: Record<string, string> = {
    [`${ROOT}/active`]: active,
    [`${ROOT}/inbox/${shot.id}.json`]: JSON.stringify(shot),
  }
  const contexts: (readonly string[] | undefined)[] = []
  on('env.get', () => ({ value: '/h' }))
  on('process.run', () => ({ value: { exitCode: 0, stdout: '', stderr: '' } }))
  on('session.id', () => ({ value: 'me' }))
  on('command.register', () => ({ value: { command: 'appshot' } }))
  on('fs.read', (_: any, e: any) => ({ value: files[e.path] ?? '' }))
  on('fs.write', (_: any, e: any) => {
    files[e.path] = e.data ?? e.content ?? e.text
    return { value: undefined }
  })
  on('fs.remove', (_: any, e: any) => {
    delete files[e.path]
    return { value: undefined }
  })
  on('fs.list', () => ({
    value: Object.keys(files)
      .filter(p => p.startsWith(`${ROOT}/inbox/`))
      .map(p => ({ name: p.split('/').at(-1), kind: 'file', size: 1, mtimeMs: 1, isLink: false })),
  }))
  on('prompt.submit', (_: any, e: any) => {
    contexts.push(e.context)
    return { text: e.text, context: e.context }
  })
  on('tool.check', () => ({ decision: 'ask' }))
  return { files, contexts }
}

test('a shot goes with the next prompt, once', async ($, on) => {
  const { files, contexts } = world(on, 'me')
  const send = (text: string) =>
    $.prompt.submit({ text, wait: false, origin: { kind: 'composer' } } as any)
  await send('what is this')
  await send('and now')
  expect(contexts[0]?.length).toBe(1)
  expect(contexts[0]?.[0]?.includes(shot.image)).toBe(true)
  expect(contexts[0]?.[0]?.split('</appshot-text>').length).toBe(2)
  expect(contexts[1]?.length ?? 0).toBe(0)
  expect(Object.keys(files).some(p => p.includes('/inbox/'))).toBe(false)
})

test('a scheduled prompt takes no shot', async ($, on) => {
  const { contexts } = world(on, 'me')
  await $.prompt.submit({ text: 'tick', wait: false, origin: { kind: 'scheduled-trigger' } } as any)
  expect(contexts[0]?.length ?? 0).toBe(0)
})

test('only shot images are allowed to be read', async ($, on) => {
  world(on, 'me')
  const check = async (file_path: string) =>
    (await $.tool.check({ tool: 'Read', input: { file_path } })).decision
  expect(await check(shot.image)).toBe('allow')
  expect(await check(`${ROOT}/shots/../active`)).toBe('ask')
  expect(await check('/etc/hosts')).toBe('ask')
})

test('a waiting shot is drawn with a Remove button', async ($, on) => {
  const { contexts } = world(on, 'me')
  on('state.get', () => ({ value: { value: { shape: 'shots-2', value: [shot] }, version: 1 } }))
  const ui = await $.ui.mount({
    plugin: 'appshot', component: 'AbovePrompt', surface: 'desktop',
    props: { hasSurvey: false, isCollapsed: false },
  } as any)
  expect(!!(await ui.find({ type: 'Text', text: /Notes/ }))).toBe(true)
  expect(!!(await ui.find({ type: 'Button' }))).toBe(true)
  await ui.unmount()
  expect(contexts.length).toBe(0)
})

test('a file that is not a real shot is dropped and blocks nothing', async ($, on) => {
  const { files, contexts } = world(on, 'me')
  files[`${ROOT}/inbox/0-bad.json`] = '{'
  files[`${ROOT}/inbox/0-elsewhere.json`] = JSON.stringify({
    ...shot, id: '2-abcdef02', image: '/etc/hosts',
  })
  await $.prompt.submit({ text: 'hi', wait: false, origin: { kind: 'composer' } } as any)
  expect(contexts[0]?.length).toBe(1)
  expect(contexts[0]?.[0]?.includes('/etc/hosts')).toBe(false)
  expect(Object.keys(files).some(p => p.includes('/inbox/'))).toBe(false)
})
