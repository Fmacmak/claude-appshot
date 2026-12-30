export type Shot = {
  id: string
  app: string
  bundle: string
  title: string
  url: string
  image: string
  thumb: string
  text: string
  isTruncated: boolean
}

declare module 'claude-code' {
  interface PluginState {
    appshot: { pending: Shaped<Shot[]> }
  }
}
