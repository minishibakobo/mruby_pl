# Ruby → Perl の逆変換の決まり

`Ppism::RubyToPerl` は、Ruby のサブセットを Perl のソースにする。正しさの基準は1つで、**変換した Perl を `/usr/bin/perl` で
動かした出力が、元の Ruby の出力と同じで、perl が stderr に何も出さないこと**。往復（Perl → Ruby → Perl）は、元の Perl と
往復した Perl の出力が同じこと。受け付ける範囲は [README](../README.md) の「Ruby → Perl」にある。

## 進め方

prism の木をそのまま歩く。自前の木は作らず、型の推論の結果はノードを鍵にした別の表に持つ。

1. **型の推論**（`Types`）: プログラム全体を見て、変数、メソッドの引数と戻り値、インスタンス変数の型を、表が変わらなくなるまで繰り返して決める。
2. **Perl の出力**（`Emitter`）: 型を見て Perl の式を選ぶ。

型は `int float str bool nil array(要素) hash(キー, 値) range sym obj(クラス) pl` と、その和。`pl` は往復のときに
`Ppism::Runtime.*` が返す「Perl の値」で、Perl の意味のまま扱う。

- 型が1つに決まらない式は、行番号つきの `Ppism::RubyToPerl::Unsupported` で止める。受け付ける Ruby は狭くなるが、違う出力を黙って出すよりよい。
- メソッド呼び出しの型は、継承した定義と子クラスの上書きの全部を合わせる。インスタンス変数の型は、継承の根のクラスごとに持つ。

## Perl の出し方

| Ruby | Perl | 理由 |
|---|---|---|
| ローカル変数 `x` | `my $x` | 最初の代入がスコープ直下の文ならそこで、でなければスコープの先頭で宣言する |
| 配列 `[1, 2]` | 参照 `[1, 2]` | `b = a; b << 4` で a も変わるのを保つ |
| ハッシュ `{a: 1}` | 順序を保つ tie の参照 | Ruby のハッシュは挿入順。Perl の素のハッシュは順序が決まらない |
| `a + b`、`a == b`（文字列） | `$a . $b`、`$a eq $b` | 型で選ぶ |
| `a / b`（整数どうし） | `rb_idiv($a, $b)` | 負の方へ切り捨てる。`POSIX::floor` は 2**53 を超えると精度が落ちるので使わない |
| 浮動小数点の表示 | `rb_fstr($x)` | Ruby は `7.0`、Perl は `7` |
| `if x`（x が整数や文字列） | `if (defined $x)` か、条件なし | Ruby で偽は nil と false だけ |
| `arr.each do \|x\|` | `for my $x (@$arr) {` | `next` / `break` がそのまま効く |
| 最後の式 | `return 式;` | `if` が最後なら各枝に押し込む |
| `even?` / `sort!` | `even_p` / `sort_bang` | Perl の名前に `?` と `!` は使えない |

- 補助の sub は、使った物だけをファイルの末尾に足す。読む人の目を本体に向けるため。
- 文字列はバイトのまま扱い、ソースに ASCII でない文字がある時だけ `use utf8` と出力の encoding を足す。
- `sort` / `reduce` は、プログラムに a か b という変数がある時だけ `$::a` / `$::b` と書く。`my $a` に隠されないため。
- `Float#round(桁数)` は Unsupported。Ruby の丸めは `sprintf` と違い、合わせきれない。
- 条件の中の `&&` / `||` は両辺を条件として出す。値として使う `&&` は、左が真偽値の時だけ受け付ける。

### nil

- `h[k]` と `a[i]` は nil になりうる型にする。`first` / `last` / `pop` / `shift` は nil を混ぜないので、空の配列では表示が Ruby とずれうる。
- 算術の被演算子とメソッドの受け手からは nil を外す。動く Ruby では、そこは nil でない。Ruby なら例外になる所で、Perl は警告を出して先に進む。

### クラス、例外、ブロック

- クラスは `package`、オブジェクトは bless したハッシュリファレンスで、`@x` は `$self->{x}`。メソッドの呼び出しは Perl の動的ディスパッチに任せる。
- メソッド名は、演算子を英語の名前に（`==` → `equals`）、`x=` を `set_x` にし、Perl の組み込み関数と同じ名前には `_` を足す。
- 例外は `die Klass->new(...)` と `eval { ...; 1 }`。Perl 自身の文字列のエラーは `rb_error` で例外オブジェクトにする。
- Perl の eval から `return` / `next` / `break` で抜けると eval しか抜けないので、eval の中に来る物は Unsupported。
- `rescue => e` の e には nil を足し、各節の中ではその節のクラスに絞る。
- ブロックは最後の引数のコード参照で渡し、ブロックを取るメソッドには、渡さない時も `undef` を渡す。既定値つき引数の `@_ < N` の判定を崩さないため。
- 捕まえない例外の終了コードは Perl が 255、Ruby が 1 で、そろえない。

### 往復

ppism が出す Ruby は、Perl の意味を `Ppism::Runtime.*` の呼び出しに込めている。逆変換は、それを Perl の演算に戻す
（`Runtime.str_eq` → `eq`）。`def f(*_args)` は Perl の sub の呼び出し規約に戻し、`Runtime.scalar_of(f())` は `scalar(f())` にする。
リストの最後か個数かを、Perl 自身に決めさせるため。元の Perl の見た目に戻すことは狙わない。

## テスト

- `assert_same_as_ruby(src)`（`test/r2p/helper.rb`）が、ruby と perl の出力を比べる。
- 出力の形を固めたい所だけ、変換した Perl の文字列を比べるテストを置く。範囲外の構文は、Unsupported になることを確かめる。
