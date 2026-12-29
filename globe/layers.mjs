// Each async source owns its lifetime. A late response cannot revive a disabled layer.
export class Layer {
  constructor(report) {
    this.report = report;
  }

  async enable(load) {
    this.disable();
    const token = this.current = {};
    this.report('loading');
    const fail = () => {
      if (this.current === token) this.disable('failed');
    };
    const ready = () => {
      if (this.current !== token || token.ready) return;
      clearTimeout(token.timer);
      token.ready = true;
      this.report('active');
    };
    token.timer = setTimeout(fail, 25000);
    try {
      const dispose = await load(ready, fail, () => this.current === token);
      if (this.current === token) token.dispose = dispose;
      else dispose?.();
    } catch {
      fail();
    }
  }

  disable(status = 'off') {
    const token = this.current;
    if (!token) return;
    this.current = undefined;
    clearTimeout(token.timer);
    token.dispose?.();
    this.report(status);
  }
}
