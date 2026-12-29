# Home Assistant Community Add-on: cups

![Supports amd64 Architecture][amd64-shield]
![Supports aarch64 Architecture][aarch64-shield]
![Supports arm64 Architecture][arm64-shield]

[armhf-shield]: https://img.shields.io/badge/armhf-no-red.svg
[armv7-shield]: https://img.shields.io/badge/armv7-yes-green.svg
[arm64-shield]: https://img.shields.io/badge/arm64-yes-green.svg
[aarch64-shield]: https://img.shields.io/badge/aarch64-yes-green.svg
[amd64-shield]: https://img.shields.io/badge/amd64-yes-green.svg

![cups Logo](https://upload.wikimedia.org/wikipedia/commons/7/71/CUPS.svg)

CUPS is a modular printing system for Unix-like computer operating systems which allows a computer to act as a print server.
The standards-based, open source printing system developed by Apple for iOS®, iPadOS®, and macOS®. CUPS uses IPP Everywhere™ to support printing to local and network printers.

## Web Admin UI

The CUPS web administration interface is embedded in the Home Assistant sidebar
via addon ingress as the **CUPS Print Server** panel (enable **Show in sidebar**
on the add-on page if hidden). It is also reachable directly at
`http://<home-assistant-host>:631/`.

- Requires `enable_web_admin: true` (default).
- Direct access remains available on port `631` as a fallback.
- `require_auth_on_admin: false` is recommended for ingress. When enabled, CUPS
  may show a browser Basic auth prompt; direct port `631` is the fallback if
  authentication does not behave as expected.
- `/admin/conf` always requires a CUPS `@SYSTEM` user.
- CUPS listens on the host network (`host_network: true`); restrict access with
  `admin_allow_subnets` and do not expose port `631` to the internet.

The addon runs a local nginx ingress proxy on the Supervisor-assigned ingress
port, allows only Home Assistant ingress and loopback, rewrites CUPS absolute
links/redirects for the ingress path, and keeps CUPS accessible to the proxy
from `127.0.0.1`.

## Important
I added and tested Samsung suppport by using [suld](https://www.bchemnet.com/suldr/suld.html) and I got ppd file from [HP support page](https://support.hp.com/ee-en/drivers/samsung-xpress-sl-m2020-laser-printer-series/16462592).
First commit from this dir is a fork from [here](https://github.com/zajac-grzegorz/homeassistant-addon-cups-airprint/commit/33829052e4ddf006c15060c65cad6a1c2f0f280d).
homeassistant-addon-cups-airprint, original can be found [here](https://github.com/alsotoes/hassio-infrastructure/blob/main/cups/README.homeassistant-addon-cups-airprint.md)

## License
GNU GENERAL PUBLIC [LICENSE](https://github.com/alsotoes/hassio-infrastructure/blob/main/LICENSE.md) Version 3

Also, have the following in mind.

THE SOFTWARE IS PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
