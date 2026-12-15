# [2.4.0](https://github.com/rees46/flutter-sdk/compare/v2.3.0...v2.4.0) (2026-12-15)


### Bug Fixes

* **example:** a card price text is read by one rule: the first run of digits, its decimal mark and the currency next to it; a card without a number is not added ([e6e2e41](https://github.com/rees46/flutter-sdk/commit/e6e2e41ac347e422253f02b2ed1e94790bd13711))
* **example:** a recommender card goes into the cart from its own texts when the product info does not come; the toast follows the line ([053abfc](https://github.com/rees46/flutter-sdk/commit/053abfc5c6046ed5a5cfd33426147da7ad3c3577))
* **example:** a repeat tap on a recommender card is ignored while its product is on the way; the event keeps the tapped block as its source, the toast shows only on the screen that asked ([a54991d](https://github.com/rees46/flutter-sdk/commit/a54991d71912c8b1b6a56bacf885a9c81ec047ac))
* **example:** a typed quantity goes into the cart once, when the typing ends, with the bar hidden meanwhile; Order placed comes in before the bought lines leave; the list keeps clear of the bottom safe area; rows are keyed by their line ([3fb464b](https://github.com/rees46/flutter-sdk/commit/3fb464bb913379a516586ca08d5964d10f816652))
* **example:** Order placed sits right above Home, so the system back and the iOS back swipe both land there ([11401e8](https://github.com/rees46/flutter-sdk/commit/11401e83cb89440f403b400bbd0eb44c5cbce02c))
* **example:** sums and prices without a formatted text group thousands by a non-breaking space ([4a9b23d](https://github.com/rees46/flutter-sdk/commit/4a9b23d9be78296c701b770c7e9ca376ce448172))
* **example:** the cart keeps one line per id, quantities of 1 to 999, merges the server cart with what was added meanwhile and survives a storage it cannot read ([dff5e02](https://github.com/rees46/flutter-sdk/commit/dff5e025bf38b5de0a08ca90886ae40940f41d67))
* **example:** the cart's title trash reads as disabled to accessibility when nothing is selected ([223e105](https://github.com/rees46/flutter-sdk/commit/223e10506e8df30455a7b0279420947266ac4cf8))
* **example:** the demo shop logs every cart event with its lines, quantities and prices, so a device run can check what went out ([b2b38b7](https://github.com/rees46/flutter-sdk/commit/b2b38b7394451ca50442792991b8ccf7dacafd9d))
* **example:** the Header's cart leaves Home's search mode before the cart opens; the shop tests keep the cart's storage in memory ([38735ff](https://github.com/rees46/flutter-sdk/commit/38735ff219593888e4e4a87f1aaafcc0bf28bc5d))
* **example:** the old price shows whenever it is above the price, its number formatted when the server gives no text ([dfecc88](https://github.com/rees46/flutter-sdk/commit/dfecc8875bcf531165b004491c4324211787262b))
* **ui:** a press on the paddings of an input field is a press on the field ([83bd664](https://github.com/rees46/flutter-sdk/commit/83bd6642bdd972b4741406cc8b3bf49885e0ba4e))
* **ui:** a product image on its own is rounded by Button LG; cards give it their own radius ([d3485d1](https://github.com/rees46/flutter-sdk/commit/d3485d16d1ef69b3a417b6f8601df6f238c2a9bb))
* **ui:** an icon-only button is a square of 48, 40 or 32 ([65eaaf2](https://github.com/rees46/flutter-sdk/commit/65eaaf2e09b9b45338defbe696def12a0e2810f7))
* **ui:** instant search rows have images rounded by Button LG, the cross of a recent search is Text/Hint ([46f3d9e](https://github.com/rees46/flutter-sdk/commit/46f3d9e80be0bc78dc93c0a61473444aa6d04d7f))
* **ui:** the bin of a review's photo stands to the right of its plate, as drawn ([1f7f86c](https://github.com/rees46/flutter-sdk/commit/1f7f86c0769deb0461b7cb9d0343d68ae315e4fd))
* **ui:** the button of the cart bar wraps under the text to the start ([dd8b2d4](https://github.com/rees46/flutter-sdk/commit/dd8b2d4f709f2dd1e8cad71fc743f2620570b2c5))
* **ui:** the button of used products in a story has the large angles ([56b8cbd](https://github.com/rees46/flutter-sdk/commit/56b8cbd5b57891cb8d215ba6c46813318c95d477))
* **ui:** the catalog puts its cards 16 under the title, the count and the button 32 under the cards and 16 apart ([d5b2458](https://github.com/rees46/flutter-sdk/commit/d5b2458882a94158ccb71252daf8d7acbb5654a7))
* **ui:** the chevron of the accordion is Text/Hint ([381efd1](https://github.com/rees46/flutter-sdk/commit/381efd119d84fa6a8dd8ddcf22e8cec0429558ad))
* **ui:** the corner of a review's photo that removes is 28, the middle of the tile opens ([5aa3074](https://github.com/rees46/flutter-sdk/commit/5aa30745017081ffdc4906bb4139f95438f0391d))
* **ui:** the cross of the filters screen is Text/Hint ([18922df](https://github.com/rees46/flutter-sdk/commit/18922dfe017e965db079072eb25e21d7a0a0aba5))
* **ui:** the cross of the popup is Text/Secondary, as Button/Close ([42a1b5f](https://github.com/rees46/flutter-sdk/commit/42a1b5ff380a24451a9b14b0e613f8fab45f9ca1))
* **ui:** the drawer's back icon is Text/Secondary and its cross Text/Hint, the page title's cross is Text/Hint ([a98d473](https://github.com/rees46/flutter-sdk/commit/a98d473ea24cf49b270f4b232e6009ffa8ee97fa))
* **ui:** the icon view of the popup draws check-shield even without an icon builder ([75d0172](https://github.com/rees46/flutter-sdk/commit/75d01723084e44d3e66b383f4dbcee2769615a60))
* **ui:** the idle bar of the dots is Neutral Subtle ([470b70e](https://github.com/rees46/flutter-sdk/commit/470b70ec7e86d5f86dca4ec84f9fd52ed5e7008a))
* **ui:** the labels of the loyalty card are Regular ([c855d17](https://github.com/rees46/flutter-sdk/commit/c855d1766f584236dd5d32ec880f674fa53dffcb))
* **ui:** the logo and the balance of the loyalty card are 20 apart ([b460768](https://github.com/rees46/flutter-sdk/commit/b460768b8fe2d9c0d08eed31153ad344ac652350))
* **ui:** the MD label of a radio does not take the letter spacing of the host's text ([817fc23](https://github.com/rees46/flutter-sdk/commit/817fc2313f02f36253a2aab1cc76c8b34423de68))
* **ui:** the message of the empty state is 18/28 ([ff44975](https://github.com/rees46/flutter-sdk/commit/ff4497503b9dd9d0a942cc93660d28a322c2130b))
* **ui:** the modal bar and the alert bar cut their content by the rounded corners ([38c9b25](https://github.com/rees46/flutter-sdk/commit/38c9b257dca521346399388cba472b0c59355ba0))
* **ui:** the modal bar takes the dark palette in both themes, as the alert bar does ([6e4fffe](https://github.com/rees46/flutter-sdk/commit/6e4fffe587faf2c80aebea26c668b4f929399dd1))
* **ui:** the product card has rounded images, the badge at the bottom left of the image and the old price 14/20 on the price's baseline ([6005f0a](https://github.com/rees46/flutter-sdk/commit/6005f0ace12b727dd64f6ac03330cff9a0b328e8))
* **ui:** the products block has its own margins of 16 and its carousel runs to its edges; the gallery and the demo shop no longer add theirs ([ae9c67c](https://github.com/rees46/flutter-sdk/commit/ae9c67c6cb7fbed90603d4711cb72ac2f376cdb7))
* **ui:** the rating's star is Semantic/Warning Subtle, Neutral Subtle without reviews ([a256f4c](https://github.com/rees46/flutter-sdk/commit/a256f4c5500271f29f3ebff0afb1c7854f05f128))
* **ui:** the results and category screens and the catalog show the magnifier of an empty answer by default; showEmptyIcon hides it ([b1b58e9](https://github.com/rees46/flutter-sdk/commit/b1b58e94db65fe6407b8fef145c245f1c8b8cd5a))
* **ui:** the results, category and filters screens have no margin above the title, and 16 under the title of results ([8960645](https://github.com/rees46/flutter-sdk/commit/8960645772fbf11f76a6c3b82160584f60e6588e))
* **ui:** the switch between grid and list shows the plain icons in both states ([748af2f](https://github.com/rees46/flutter-sdk/commit/748af2f603117d5ec85264f56e65f286a8887d5c))
* **ui:** the title of a grid or list block stands 16 over the cards, as in the carousel ([afde824](https://github.com/rees46/flutter-sdk/commit/afde8242f4083f05d433d18dc5884cc95f422cad))
* **ui:** the title of search results keeps 8 under it again, so the cards start 24 below; the category stays at 16 ([a3a1de4](https://github.com/rees46/flutter-sdk/commit/a3a1de4a902478d80bf4858ce2ac802c9c3f3925))
* **ui:** the title of search results keeps 8 under it, as drawn ([0227a6f](https://github.com/rees46/flutter-sdk/commit/0227a6fb682eb9cb1bd47ae100f81044c4c0427d))
* **ui:** the titles of a category and of search results are drawn as in the design file: back angle-large-left, title 20/32, the switch in the row of results, rows 4 apart, the cross of a tag Text/Hint ([558be14](https://github.com/rees46/flutter-sdk/commit/558be14b6a21c858e59c6b69c59e6c60dffc383a))


### Features

* **example:** the demo shop has the Header on every screen, a search row on home, a cart and an order placed screen ([a502e0f](https://github.com/rees46/flutter-sdk/commit/a502e0f105a348bf762c56fdc0116860a7afcb2d))
* **example:** the demo shop keeps a cart and favorites between launches and sends their events ([7901c5e](https://github.com/rees46/flutter-sdk/commit/7901c5e283608f4d7d55e226beaf16ddf76d9617))
* **example:** the icon view of the popup in the gallery shows the kit's check-shield ([8014c4f](https://github.com/rees46/flutter-sdk/commit/8014c4fee0f8215a0fc327bb5527a6d3350a2f08))
* **example:** the UI Kit gallery has the Cards tab and the new states of the existing components ([7fffc68](https://github.com/rees46/flutter-sdk/commit/7fffc68307b406838bca00abd18e2d4469d93b67))
* **example:** the UI Kit gallery shows the new and the changed components ([a6a0caf](https://github.com/rees46/flutter-sdk/commit/a6a0caf244fe12e601dd4cea83c575dcbb04af7e))
* **example:** the UI Kit gallery shows the radio group ([031bc34](https://github.com/rees46/flutter-sdk/commit/031bc3450a2c136c5d06933fb7772252fef42a51))
* **ui:** a heart in the product card, in the lists of cards and in the screens with them ([1c5b355](https://github.com/rees46/flutter-sdk/commit/1c5b35584d29820f6409641a71fdb739607aaa35))
* **ui:** a tag can tint its cross itself: Text/Light Hint on a primary tag, Text/Hint on a secondary one ([6c4ed09](https://github.com/rees46/flutter-sdk/commit/6c4ed09493617ae42c92ef4cebe0c1dee0da6387))
* **ui:** add 27 icons of the updated design file ([056a6a6](https://github.com/rees46/flutter-sdk/commit/056a6a68c8b6613114863f364b702a25de3ed64e))
* **ui:** add the cart bar ([0f80d80](https://github.com/rees46/flutter-sdk/commit/0f80d806e5ff4357d704840cb19696fe882d7a04))
* **ui:** add the cart item ([65e611d](https://github.com/rees46/flutter-sdk/commit/65e611d2c672d5a934a2d277fc67c23549b4c59d))
* **ui:** add the catalog drawer with its scrollbar ([00dcee9](https://github.com/rees46/flutter-sdk/commit/00dcee993d2b2bd06228b0016e38f33e35575deb))
* **ui:** add the category card ([8f79825](https://github.com/rees46/flutter-sdk/commit/8f79825250cba1b1c4b6b132f61b90903b5b43f0))
* **ui:** add the dropdown ([52673f4](https://github.com/rees46/flutter-sdk/commit/52673f45dd5c536798d98665d315a9059b8b6712))
* **ui:** add the full-screen viewer of a review's photos ([276b197](https://github.com/rees46/flutter-sdk/commit/276b197dfe0e9954f24bd6e2e90f24c3f0e4b819))
* **ui:** add the header, the page title, the section title, the menu item and the message date ([5989c9d](https://github.com/rees46/flutter-sdk/commit/5989c9d7e3780fb333f02dce24dd8eb97558bd4f))
* **ui:** add the heart badge, the review stars, the full rating, the status and the avatar ([b3939c7](https://github.com/rees46/flutter-sdk/commit/b3939c78918ee84c7293940af058d5797446d552))
* **ui:** add the message bubble ([ec8cbd8](https://github.com/rees46/flutter-sdk/commit/ec8cbd826744fe3aad16612723ccf730322ea2d1))
* **ui:** add the message group ([6dacba5](https://github.com/rees46/flutter-sdk/commit/6dacba55bd21a73b109163ad1a39f70d7f82a5e3))
* **ui:** add the order card ([d10bd7f](https://github.com/rees46/flutter-sdk/commit/d10bd7f8f513e9bf8d1cc6a901439fd59dc77be1))
* **ui:** add the order product ([9e5157a](https://github.com/rees46/flutter-sdk/commit/9e5157a61223745632bf9ded5adc23d8027594f0))
* **ui:** add the photos of a review ([2ab8ee4](https://github.com/rees46/flutter-sdk/commit/2ab8ee472d08ea9abdf8c8b222d820fdacce455d))
* **ui:** add the product gallery ([98592ab](https://github.com/rees46/flutter-sdk/commit/98592abb334e0ce38d79ac79b9836b8a3fe9f3da))
* **ui:** add the profile card ([0c598db](https://github.com/rees46/flutter-sdk/commit/0c598dbf1da9161194b8c89f8de5132a34af51f4))
* **ui:** add the progress bar, the state, the modal bar and the alert bar ([afdeabf](https://github.com/rees46/flutter-sdk/commit/afdeabf4dd2c9f5031119e84a2eb2d653dc3ff77))
* **ui:** add the radio group ([681ba9d](https://github.com/rees46/flutter-sdk/commit/681ba9db099c86d64d4174004c5b5a7f0b358a61))
* **ui:** add the rating bars ([95f9fea](https://github.com/rees46/flutter-sdk/commit/95f9fead2d616d17520e347d243122e90846b8ce))
* **ui:** add the rating summary ([aee15e9](https://github.com/rees46/flutter-sdk/commit/aee15e95dd9797704851a19baac34c4165c74f70))
* **ui:** add the review of a product ([9eb7989](https://github.com/rees46/flutter-sdk/commit/9eb798938c366d9a9c899888f01e5ce7c72e24c0))
* **ui:** add the reviewed product ([2980032](https://github.com/rees46/flutter-sdk/commit/298003266d2016ff27e85ff5b31ba588c4881afb))
* **ui:** add the semantic, neutral and brand tokens of the updated design file, the disabled opacity, a white light Background/Input and a dark Neutral Subtle of [#333333](https://github.com/rees46/flutter-sdk/issues/333333) ([f88b738](https://github.com/rees46/flutter-sdk/commit/f88b738a38130a493f9bb3e42a650da4c3670d52))
* **ui:** add the toggle, the radio and the radio with a label ([eb64d32](https://github.com/rees46/flutter-sdk/commit/eb64d32024ccb26b67515b3d8b091d17af5aa6e5))
* **ui:** add the user's review ([06cc338](https://github.com/rees46/flutter-sdk/commit/06cc3386f9a37cfe9199a2795c1c1b54b7f2291d))
* **ui:** bars are the default dots, so every carousel of the kit shows bars ([11233a0](https://github.com/rees46/flutter-sdk/commit/11233a05c812cbe33ba0142da0689513ba86835c))
* **ui:** empty results and an empty category show a magnifier of 80 over the message ([07c728b](https://github.com/rees46/flutter-sdk/commit/07c728b8c9aacf6b67fde59c4ad5e71f38dde51a))
* **ui:** the action of the cart bar can be disabled ([2e6eb7e](https://github.com/rees46/flutter-sdk/commit/2e6eb7ec1f4d379afc4579955d81123dbdbcad8d))
* **ui:** the arrow of subcategories in the category title and on the category screen ([b417894](https://github.com/rees46/flutter-sdk/commit/b41789492d0e48b85eca2f981e242760b774d6a4))
* **ui:** the avatar has the info, success, warning and danger grounds ([ae0da00](https://github.com/rees46/flutter-sdk/commit/ae0da00af1db231c2c02e921983f7b49da748777))
* **ui:** the back button of the titles is "Back" for the reader, replaceable through backLabel ([923364a](https://github.com/rees46/flutter-sdk/commit/923364a83c7c748324f226ce512501e8175e69c6))
* **ui:** the badge has the Primary, Secondary, Success and Info views and is never narrower than its height ([b48806f](https://github.com/rees46/flutter-sdk/commit/b48806f63791235d0d765632cf785685d8ab7af3))
* **ui:** the button group has text segments and the Secondary view; the Primary one is Brand/Primary with Text/Light Primary in both themes, the small group's radius is Button SM ([f5d5d32](https://github.com/rees46/flutter-sdk/commit/f5d5d323b36fc421aa523325fdd513b6f55be086))
* **ui:** the checkbox with a label has a small size, the disabled mark is Text/Light Hint, the reader gets its role and state and the touch target is 44 ([2b31117](https://github.com/rees46/flutter-sdk/commit/2b311171c6836707529e91430d84ced4d846905a))
* **ui:** the dots can be bars, the product gallery and the photo viewer are on bars ([bc406d5](https://github.com/rees46/flutter-sdk/commit/bc406d573d4d9841a8dd1c62b4af277735813ee8))
* **ui:** the dots can stand on dark ([72cee5e](https://github.com/rees46/flutter-sdk/commit/72cee5e3833bd68381937c327601e2ca0af0feca))
* **ui:** the heart badge has a large size of 32 ([33366b1](https://github.com/rees46/flutter-sdk/commit/33366b1bea430c7e79273e329f35a5a1a4cd6fd0))
* **ui:** the icon view of the popup draws check-shield of Semantic/Success when the host gives no icon ([02a91f6](https://github.com/rees46/flutter-sdk/commit/02a91f69a945189abea51c7a3a2ea44e7bfaeb65))
* **ui:** the input field can have many lines ([012c38e](https://github.com/rees46/flutter-sdk/commit/012c38e18043563ce7ff2beb707f98de2c3a161f))
* **ui:** the input field has a label, a message, the danger state, the Number and Password types and the design file's icon colours; add the field label and the field message ([724f771](https://github.com/rees46/flutter-sdk/commit/724f7717c51a56ceccd41cde974e8ecda39fa8b6))
* **ui:** the title takes the arrow of subcategories as well ([a726cd8](https://github.com/rees46/flutter-sdk/commit/a726cd8448b2a4627c30b261a80f08bfec1f91b7))
* **ui:** кит по обновлённому макету Figma и корзина в демо-магазине ([#34](https://github.com/rees46/flutter-sdk/issues/34)) ([00a30b3](https://github.com/rees46/flutter-sdk/commit/00a30b383970e8bd31dfe1b7cb8dbf23daa5a000))





# [2.3.0](https://github.com/rees46/flutter-sdk/compare/v2.2.0...v2.3.0) (2026-12-14)


### Bug Fixes

* **games:** a game that cannot be opened returns false instead of throwing ([0a6493c](https://github.com/rees46/flutter-sdk/commit/0a6493c931bd6032f68b6226964a4bf95e59e201))
* **games:** a vibration of NaN or an endless length does not break the bridge ([25ceb19](https://github.com/rees46/flutter-sdk/commit/25ceb1991f12884bb0a35eb6b5830fda8001b664))
* **popups:** a banner of a group with a personal promo code takes the code from its list once while the group is on the screen and shows it in place of {{promo_code}}; without a code it is skipped, as a popup is ([9acfd8b](https://github.com/rees46/flutter-sdk/commit/9acfd8bdf6294483c22bbb57e5c9f15dcd55cee7))
* **popups:** a banner the layout brings on the screen without a scroll sends show ([0c295ec](https://github.com/rees46/flutter-sdk/commit/0c295ecc358223cd4aaa48bb7a0c65a798a1cbb3))
* **popups:** a carousel of a banner group keeps the banner on the screen by its id when the feed comes again, in the order of the feed for equal priorities, and goes on rotating from it without a new interval when the banners are the same — it jumped to another banner on each refresh ([c936f78](https://github.com/rees46/flutter-sdk/commit/c936f78891088de516d45af0863dce75318e1ef5))
* **popups:** a popup of a trigger is not shown on another screen or in the background — a screen change drops the trigger popups waiting for the slot, and one whose images or promo code came after the app left its screen, went to the background, stopped the engine or the automatic presentation, or after it left the list, is skipped with no show; a manual show is shown as before ([2681702](https://github.com/rees46/flutter-sdk/commit/2681702f1bc1e2d14854fd4984d7d6d1e988960d))
* **popups:** a popup that comes while a game of the SDK is opening, open or leaving the screen, by a trigger or by show(id), waits for the game to close and shows then if it still fits — the same screen, the app in the foreground, its frequency and limits — sending show only when it is on the screen; the popups shown before the game stay under it and take no touches, as the navigator kept their overlay entries over the game's route ([7ddcaeb](https://github.com/rees46/flutter-sdk/commit/7ddcaeb4769e957b8305e5976f7211a67f3d6f59))
* **popups:** a popup's game button closes the popup once the game is on the screen, and a game that cannot be shown opens the button's fallback link with the popup still there — the popup closed at the tap, before the game was opened, and nothing followed when it was not ([d041c64](https://github.com/rees46/flutter-sdk/commit/d041c64263c81e221f2d176a121dbc80d6a7a699))
* **popups:** a popups v3 list that did not come — no network, 5xx, no did — is asked again after 30 s in the foreground, and a screen or a banner group asks for a missing or stale list too, so the engine no longer stays without popups until the app goes to the background after its first list failed ([8801475](https://github.com/rees46/flutter-sdk/commit/88014751780522468fb4760e742a71ab98df2ca4))
* **popups:** numbers beyond a double or a Duration do not break the feed ([189c003](https://github.com/rees46/flutter-sdk/commit/189c00357e5e684c07f15dd283e3f5e49c19474f))
* **popups:** the carousel of a popup mirrors right to left ([c3a0aef](https://github.com/rees46/flutter-sdk/commit/c3a0aefbf313e326f6f9b00aa11e27a0682a611e))
* **popups:** the image preload keeps only the loads in flight ([79191af](https://github.com/rees46/flutter-sdk/commit/79191af56c9b979d8cac256c85dcec8f18bfdc67))
* **stories:** a second tap on a link campaign that is still sending its events does nothing ([2d869dc](https://github.com/rees46/flutter-sdk/commit/2d869dc59e13f76e6517ebf79e1ff956c3c2ebdc))
* **stories:** a video taken away before it is ready lets go of the download bytes ([cdbbaba](https://github.com/rees46/flutter-sdk/commit/cdbbaba92f8a03a0f84b02f81119ff8924ddb7f1))
* **stories:** clamp v3 text font size to 8–96 ([5dbe40b](https://github.com/rees46/flutter-sdk/commit/5dbe40bda300fca252a2109b01236416e3635b9b))
* **stories:** the answer of a slide widget is kept on the device, as poll answers are ([0da5db7](https://github.com/rees46/flutter-sdk/commit/0da5db7033f8a738dba9444dcc576e9c9cc79992))
* **stories:** the end of the video of the last slide sends complete once ([344122a](https://github.com/rees46/flutter-sdk/commit/344122a75090a9b0853c9038d236092ba77fbc66))
* **stories:** the saved folder waits for the events of its block, as the feed does ([6c54f6a](https://github.com/rees46/flutter-sdk/commit/6c54f6a1557a7869e24c465e4d51b705112c0253))


### Features

* **games:** games of the dashboard open full screen through PersonalizationGames and PersonalizationGameSource, named as in the native SDKs; this release makes public the stories over API v3, the popups v3 and the games ([769d027](https://github.com/rees46/flutter-sdk/commit/769d02777a292db0b60ec46500aaad600b805714))





# [2.2.0](https://github.com/rees46/flutter-sdk/compare/v2.1.0...v2.2.0) (2026-11-24)


### Bug Fixes

* **stories:** a poll answer over API v3 the server accepted is shown before it is saved and stays when saving fails, instead of being rolled back as a failed send; a percent JSON cannot write (NaN, infinity) is saved as the card shows it, and an encoding or storage error only skips the saved record ([2b2e85b](https://github.com/rees46/flutter-sdk/commit/2b2e85b9f24d187ea8df4fae5f86e397889cd0da))
* **stories:** a poll card over API v3 keeps 16 from the sides instead of 12, and a card lifted to fit stays 16 above the bottom row (the sound button, Used products) while it is shown, else 16 above the safe area's bottom ([2823dee](https://github.com/rees46/flutter-sdk/commit/2823dee864c352477bdc9487e181df421c8882f2))
* **stories:** a poll over API v3 counts as answered as the web's hasAnswer does — option ids, a non-empty text or a numeric rate — also for an answer sent in this process; what it shows goes from the answer sent from the same feed element, a freshly loaded feed's answer, an answer sent earlier in this process from the same place (with no did too), to the saved record; a saved record that cannot be read is deleted ([ce36247](https://github.com/rees46/flutter-sdk/commit/ce362470f1bcda91e52a01090da0e84223c56e20))
* **stories:** a slide over API v3 without media takes the kit's light or dark text by the higher WCAG contrast against its background_color instead of a luminance threshold, and its colours — the slide, its letterbox, a text block's text and background — are read by one parser, as CSS reads them on the web: #RGB, #RRGGBB, #RRGGBBAA, rgb() and rgba(); the old feed keeps its colours ([89b274f](https://github.com/rees46/flutter-sdk/commit/89b274f0e25897c1a37b6eef125e9c8c3fc00368))
* **stories:** a story over API v3 with nothing to show from its start is finished as the web SDK finishes it — viewed, the next story opens, after the last one the viewer closes; a story of skipped slides only stays in the bar, opening it passes on, and an empty viewer is never shown (show, handleLink and a swipe onto it too); a link's slide only sets the first open, then the story starts where it was left, and shared_open carries the slide it opened at ([ee378c3](https://github.com/rees46/flutter-sdk/commit/ee378c3fbef179d2161b99c6844ef7fcb90b6866))
* **stories:** every poll element of a slide over API v3 is drawn, each as its own card at its own y_offset, as the web SDK renders each one, instead of the first only; the slide stands while any of its cards holds it ([1ec9d21](https://github.com/rees46/flutter-sdk/commit/1ec9d21be44545f33aa040ece66758ab32260823))
* **stories:** going back on the first slide of the first story over API v3 closes the viewer, as the web SDK does, instead of restarting the slide; going back into a story with nothing to show steps over it. The old feed keeps the restart ([91032f9](https://github.com/rees46/flutter-sdk/commit/91032f910bdd38d8c88f7888226cccdc7ef294ee))
* **stories:** over API v3 a forward swipe on the last story marks it viewed and closes the viewer, and a vertical swipe longer than 100 up or down closes it, as the web SDK does; swipes are measured from the touch, as the web measures them, and the old feed keeps its swipes ([d440106](https://github.com/rees46/flutter-sdk/commit/d440106c3b7f9787358ec83f02fc33ad355ae0c3))
* **stories:** stories over API v3 follow the last cross-platform rules: a back swipe on the first story closes the viewer as the web does, a story stepped over going back is marked viewed as going forward, a translucent background_color lies over the viewer's black also for the text scheme, and a valid opacity replaces the alpha of a #RRGGBBAA or rgba() text background while without one the colour keeps its own ([1aca8ae](https://github.com/rees46/flutter-sdk/commit/1aca8ae3d558ae579f8203f32d4efa8b6618db50))
* **stories:** text blocks over API v3 take bold from bold first and text_bold only without it, italic from italic and else text_italic, each of true, 1 and "true", and read the background opacity as the web's calculateOpacity does: a number is percents ("0.5" is 0.5 %, "50" and "50%" are 50 %) and a background colour without an opacity is painted opaque; the old feed keeps its rules ([a1f660b](https://github.com/rees46/flutter-sdk/commit/a1f660b4b24af40f82ab6598e4af1cd8dffadda7))
* **stories:** the Android bridge reads a video's audio track on a thread of its own per read and gives up after 5 s, so a hanging network read neither holds the next ones nor leaves the answer pending; an answer that is late or unreadable keeps the sound button, as the button hides only when no audio track is confirmed; the viewer reads the cached file when the cache has filled meanwhile, and stops waiting for the bridge after 6 s ([b4ce8f1](https://github.com/rees46/flutter-sdk/commit/b4ce8f10916ef0875331e11021da136d450407ad))
* **stories:** the built-in poll texts of stories over API v3 are the web SDK's English constants (Answer again, Failed to send the answer. Please try again, Send) whatever the device language, replaced by the element's labels and the poll's submit_label as on the web; the host's poll texts of PersonalizationStoriesV3 and handleLink take these defaults again, as on master ([dbc8cc3](https://github.com/rees46/flutter-sdk/commit/dbc8cc3c2e6e841f379732d680f253ffa319b741))
* **stories:** the header element, text_italic and the monospace and case-insensitive font_type of text blocks are read only for stories over API v3, so the public getStories and the old feed keep the model and the text blocks of master ([0f69e3b](https://github.com/rees46/flutter-sdk/commit/0f69e3bad6ee9fac1b778f5c2ce1766e9f7fd870))
* **stories:** the header of a slide over API v3 has a 40 icon, 12 to its text, under the cross row, and text blocks are laid out with it so they stand below it instead of under it, their y_offset still measured from the whole slide ([02c046b](https://github.com/rees46/flutter-sdk/commit/02c046bc989d138903653c3cb7941605967c0048))
* **stories:** the ring of a story over API v3 in the bar lights no segment before start_position: all of them once the story is viewed, none before, as start_position says where it opens and not what was seen ([a9c74eb](https://github.com/rees46/flutter-sdk/commit/a9c74eba4b0f21fc8b27a39f539b67d2751f8d18))
* **stories:** the sound button's choice of stories over API v3 is kept on the device per shop, as the web SDK keeps it per site; a shop with no saved choice starts muted ([2e5468b](https://github.com/rees46/flutter-sdk/commit/2e5468b0de415abe2065adf27873a320ed8c7693))
* **stories:** the viewer of stories over API v3 keeps a mute state of its own instead of restoring the saved choice into the one the old viewers share, so the old feed's sound stays exactly as before; only the sound button's choice is saved per shop, volume up unmutes the viewer on top without saving it ([5277044](https://github.com/rees46/flutter-sdk/commit/52770440307b32a7257322ac6c22f552a0cfa683))


### Features

* **stories:** poll answers of stories over API v3 are kept on the device for 90 days by did, poll kind, code, story and slide as the web SDK keeps them, the feed's answer winning over the saved one; a rate whose band has a question asks it with a comment field of up to 5000 characters and sends the same rate with the comment, then the band's success; the card shows what the web shows (no results header, no vote count, thanks_text after the rows), colours the scale with the kit's danger and warning tokens, sits at y_offset up to 16 above the slide's bottom, and its built-in texts are Russian or English by the device language ([9f5483e](https://github.com/rees46/flutter-sdk/commit/9f5483eda7966e85b359bebf731cdfab76645f2f))
* **stories:** stories over API v3 behave as the web SDK does: a story opens at the feed's start_position and where it was left in the session, it is viewed by the feed's viewed or once left forward; media is decided by the slide type and a slide without media takes its background_color; a header is drawn with the kit's type and its tap sends click and opens its link; a text block without font_size takes the kit's body size, text_italic and monospace are read; a button without a link only sends click; copying a promo code sends no click; Share hands over the slide's link or the story's as it is, without r46_slide. The old feed keeps the kit's rules ([38f8ef4](https://github.com/rees46/flutter-sdk/commit/38f8ef4302f2c6104614d189124e260c29f56a7f))
* **stories:** stories over API v3 skip a slide that is neither image nor video and has no product element, as the web SDK does (no view, going forward and back passes it, a story of such slides only is not shown), and a product slide without buttons has no More info button, as the web; the old feed keeps both ([6046900](https://github.com/rees46/flutter-sdk/commit/6046900727cfb5a0a8faf0c09227280ba0742808))
* **stories:** the feed, the story of a link and the events of stories over API v3 carry sid, the device's A/B segment, the stream and testmode as the web SDK does, poll answers and reviews carry sid, stream, testmode and their source (source_type stories, the story and the slide as strings) instead of story_id and slide_id, and going back on the first slide sends view again ([14830c0](https://github.com/rees46/flutter-sdk/commit/14830c0a4af6e809215a0fd5847a1c2a90baf35a))
* **stories:** the viewer of stories over API v3 keeps the sound button's choice on the device and shows the button only for a video with an audio track, as the web SDK does; the bridges read the track list off the main thread (Android MediaMetadataRetriever, iOS AVURLAsset) through storiesVideoHasAudio, and a video whose tracks cannot be read keeps the button ([50e1da8](https://github.com/rees46/flutter-sdk/commit/50e1da8b169ca480026283919258016b44746a66))





# [2.1.0](https://github.com/rees46/flutter-sdk/compare/v2.0.0...v2.1.0) (2026-11-20)


### Bug Fixes

* **popups:** a server popup goes to onPopup or on screen as the native SDK hands it over, since the native SDKs now wait out its delay before they do, so it no longer waits the delay twice ([d89cafc](https://github.com/rees46/flutter-sdk/commit/d89cafc3e31870bea3ce133eedc183985ea22e12))
* **segments:** Segment.type is a string, empty when the server gives a segment none, as the contract and the native SDKs 2.55.0 and 3.41.0 have it, instead of nullable ([f6873e2](https://github.com/rees46/flutter-sdk/commit/f6873e22d1ab6dd78cfee63650573dc8736c34ed))


### Features

* **tracking:** the bridges build on the Android SDK 2.55.0 and the iOS SDK 3.41.0, and slider and agentSearch go to the native SDKs as their bridge-only raw sources, in an event's recommended_by and in setSource, instead of being refused ([6f5e8c8](https://github.com/rees46/flutter-sdk/commit/6f5e8c87602a988b188c58ee80526a7fbc4dfc1b))





# [2.0.0](https://github.com/rees46/flutter-sdk/compare/v1.6.4...v2.0.0) (2026-11-19)


### Bug Fixes

* **android:** a dismissed notification of the plugin is track/closed and onClosed, a push the app may not show is not reported opened, and Dart's onToken hears only a token the SDK got from its provider, not one the app handed over or one the SDK already had ([2345d68](https://github.com/rees46/flutter-sdk/commit/2345d6871a89c70cd1cc732364f43f9acefc9379))
* **android:** a notification the plugin draws hands the whole push to the SDK when it is shown and tapped, so the onOpened and onClicked callbacks get its texts, buttons and target, the screen the app opens; the legacy push callbacks carry the shop id ([b9379e9](https://github.com/rees46/flutter-sdk/commit/b9379e975e0fd5679065b46cb433761c599ada21))
* **android:** an engine that detaches takes only what it connected: a background engine no longer drops the app engine's popup sinks, which now go back to the engine connected before it; the plugin's push listener draws and reports pushes on a thread of the process, so after Back out of the app the next push is still drawn and its track/opened sent, and only the hand-over to Dart needs an attached engine ([d2c942c](https://github.com/rees46/flutter-sdk/commit/d2c942c5862d8d86ce7b67a86632aee7daf1608c))
* **android:** Dart's copy of the push tokens follows setPushToken before the call completes ([4a85ff4](https://github.com/rees46/flutter-sdk/commit/4a85ff4d922a152594b54e26ba885f96e7d32a20))
* **ios:** a push event of a shop not started yet — the tap that launched the app — waits for the shop's initialize, then goes to the SDK, its clicked and callbacks with it; Dart's copy of the push tokens follows setPushToken at once, and Dart's onToken hears only a token the SDK got from APNs or FCM ([7ae0640](https://github.com/rees46/flutter-sdk/commit/7ae06407b051ad9aa8199bb0ee1155c78db4842f))
* **ios:** a push provider Dart names that iOS does not know fails the token read as invalidArgument, not as an untyped channel error ([4ae4ec1](https://github.com/rees46/flutter-sdk/commit/4ae4ec1781a7a879c41a19258e5b1972b030cb69))
* **ios:** every tracking call goes to the native tracking.async, so its Dart future completes once the queue accepted the event, as on Android, and an event the server refuses later is still a success; a shop's events reach its queue one after another in the order Dart sent them ([29638fe](https://github.com/rees46/flutter-sdk/commit/29638fe116be37e69233993a9e59b5049fc3f31b))
* **ios:** notifications.getHistory carries the answer's status and each message's channel, campaign id and statistics, as on Android; the Swift package builds on the native iOS SDK's commit with that model until its release, the podspec stays on 3.40.0 ([317b882](https://github.com/rees46/flutter-sdk/commit/317b88267ed335a59393f0b797708e370e0c1adc))
* **ios:** the released Category is imported by name, so the plugin still compiles where the module and its facade share one name; the app host defaults to the native SDK's own; checks refuse a type qualified with the module name ([202cb45](https://github.com/rees46/flutter-sdk/commit/202cb457ac790c0dd70861a5030484ae8572722f))
* **sdk:** REES46.initialize of a shop that is initialized already returns its live handle, as the native SDKs do, instead of a second handle over the same native instance whose release stopped the other; another configuration is logged as already_initialized and not applied ([0063137](https://github.com/rees46/flutter-sdk/commit/00631374a15e80de8fc6bfc2db642094611ff0fe))
* **sdk:** the deprecated methods behave as in 1.6.4 again: each goes to the native SDKs' released method over a channel of its own, answers with the JSON 1.6.4 read — the API's discount, the server's loyalty envelope, the email of a join, the image size of a recommendation block — and fails with 1.6.4's error codes; their 1.6.4 tests pin it ([6ec7585](https://github.com/rees46/flutter-sdk/commit/6ec7585f0e2589ca5257fc3314a3e25c06d08537))
* **sdk:** the deprecated trackPurchase and trackEvent complete once the shop's queue accepted the event (Android tracking.queued, iOS tracking.async through the shop's tracking line) instead of waiting for the server, which on the new core could be days without network; their 1.6.4 argument checks and error codes stay, and a later server refusal is not reported ([7d4fefb](https://github.com/rees46/flutter-sdk/commit/7d4fefbf2680dad26e7af73e7067cae3541a6b0a))
* **sdk:** the init's answer no longer takes back a newer state the native side told meanwhile, so a quick /init leaves the shop ready and ready completes, also while the notification permission alert is up ([261c7b5](https://github.com/rees46/flutter-sdk/commit/261c7b5ce46ed59eb5385e58dd6c14507d274a51))
* **sdk:** the released PersonalizationSdk.initialize completes once the native SDK took the configuration, as in 1.6.4, so a first launch without network no longer hangs it and a refused shop no longer fails it; waiting for the shop and shopBlocked stay with ready. Push callbacks set on a handle without a shop id before initialize become the shop's at initialize instead of being dropped ([822a7af](https://github.com/rees46/flutter-sdk/commit/822a7af03636129ecb2926a3e3b6f8cf9ff86a1d))
* **tracking:** tracking.purchase refuses an empty orderId or an order without lines with invalidArgument on both platforms before the channel call, and only a valid purchase reaches the popups' purchase trigger ([38bb1ab](https://github.com/rees46/flutter-sdk/commit/38bb1ab0221f21c95b8c7be0fc5e010c33465234))


### Features

* **android:** a process started only to deliver a push registers the stored shops and starts none, so it sends no /init: the push's events go by the stored device id, the shown one through the SDK's routing, and Dart's initialize makes the full instance ([8adcd15](https://github.com/rees46/flutter-sdk/commit/8adcd15bc3f2d3978ec60ac9028252103476cadb))
* **android:** every shop runs on the native SDK's new core, every namespace method answers with the contract's models and the native error's type and codes, tracking goes through the native tracking namespace, and pushes the plugin draws are reported shown ([47afab0](https://github.com/rees46/flutter-sdk/commit/47afab04198a05eb3ada5c9c7720506ed15650f3))
* **android:** every tracking call goes to the native tracking.queued, so its Dart future completes once the queue accepted the event, as on iOS, and an event the server refuses later is still a success; the plugin builds on the native Android SDK's commit that has it, until its release ([7c354db](https://github.com/rees46/flutter-sdk/commit/7c354db14de75412e4e6adbbfaef9a9e8402797e))
* **bridge:** the channel's root takes flush, release and deleteUserCredentials of the shop's native instance; on release the plugins let go of the shop first — its state subscriptions, its popups, the push path that held it — so the released instance tells Dart nothing more and the next initialize starts a fresh one ([b56dc48](https://github.com/rees46/flutter-sdk/commit/b56dc48e13f31e7f716800e0cd3a4cf2f8bcdc25))
* **ios:** the plugin starts each shop on the native SDK's new core and answers every namespace method of the typed channel with the native model, its state and push events reaching Dart, and failures as the native error's type with its HTTP code ([48be4aa](https://github.com/rees46/flutter-sdk/commit/48be4aaa7fc8fabd80c95fe2f00948614b119ee5))
* **sdk:** every domain is a namespace of the shop's handle — products, collections, recommendations, search with the agent, cart, profile, subscriptions, segments, notifications, stories, predict, loyalty and sliders and reviews — answered by the native SDKs with the contract's models and failing with an SdkException; the released methods are their deprecated delegates ([f32b47f](https://github.com/rees46/flutter-sdk/commit/f32b47f98e6cd3fc7145c27a534d364f2600a344))
* **sdk:** every shop runs on the native SDKs' new core ([aa6fc37](https://github.com/rees46/flutter-sdk/commit/aa6fc3758a1a44cb7eb09f2795ff02b60a1fa1d8))
* **sdk:** products, collections, recommendations and search answer with the contract's catalog models from package:rees46_sdk/models.dart: a field the answer does not have is null, brands are Brand with their counts, the facets are SearchFilter and IndustrialFilters with ColorFilter and SizeFilter; the released classes of the same names stay in the main library for the deprecated methods ([022227e](https://github.com/rees46/flutter-sdk/commit/022227e480063663f37a245090889f956df7ce04))
* **sdk:** the contract's remaining parts for Flutter 2.0: REES46.setLogHandler hands the native SDKs' log messages and those of the SDK's own Dart code to the app as SdkLogMessage by each shop's logLevel; REES46Config takes appDomain, deviceId, logLevel and storageKey and passes them to the native SDKs (enableLogs deprecated); stories.get answers with the contract's stories models from package:rees46_sdk/models.dart, a story product without a discount having no oldPrice; an agent message without an id has none; a loyalty level without a code is no level; the bridge refuses slider and agent_search sources until the native SDKs take them; notifications.readPushToken goes in favour of the contract's getPushToken; popups read the session from the bridge's copy instead of polling ([285b7fb](https://github.com/rees46/flutter-sdk/commit/285b7fb865ff559efc6904e6711f39587a615830))
* **sdk:** the facade's resolution errors are the contract's Rees46Error as Rees46Exception, a sealed class with the type unknownShop or ambiguousShop; the released UnknownShopIdException and AmbiguousShopException are its two cases, so code that catches them keeps working ([8291604](https://github.com/rees46/flutter-sdk/commit/82916041b0f00b759365beb891d993c445b4ddd9))
* **sdk:** the handle's root has flush, release and deleteUserCredentials: after release every call of the handle is notInitialized, it leaves the registry and the shop can be initialized again, and the mirrored device id follows the customer deleteUserCredentials forgot ([0e73d34](https://github.com/rees46/flutter-sdk/commit/0e73d34b88ead05ac589647f9639805b6c3353f8))
* **sdk:** tracking.purchase takes the contract's PurchaseTrackingRequest and an optional source, storyView and storyClick take the ids as positional arguments, setSource returns nothing, an empty id is invalidArgument as a failed future; PushEvent is the contract's delivered, opened, clicked and closed, sent by name, and the released push callbacks hear handlePush as in 1.6.4 ([115d33e](https://github.com/rees46/flutter-sdk/commit/115d33e2caa182712ff8451466e5989e1dfb4c9f))
* **tracking:** TrackingSourceType gains the contract's slider and agentSearch (agent_search); the bridges map a type to the native one by its wire value, so they go once the native SDKs know them and are invalidArgument until then ([ddd2dfe](https://github.com/rees46/flutter-sdk/commit/ddd2dfe594c0a45b1edb7fdd545ba3866328373e))


### BREAKING CHANGES

* **sdk:** stories.get returns the StoriesBlock of package:rees46_sdk/models.dart, whose StoryProduct.oldPrice is nullable; AgentMessage.id is nullable; REES46Config.enableLogs is deprecated in favour of logLevel
* **tracking:** TrackingSourceType has two more values; an exhaustive switch over it needs cases for slider and agentSearch
* **sdk:** the namespaces' catalog answers are the contract's Product, ProductsListResponse, CategoryResponse, CollectionResponse, RecommendationResponse and Search*Response from package:rees46_sdk/models.dart, with nullable fields instead of "" and 0
* **sdk:** tracking.purchase takes a PurchaseTrackingRequest, tracking.storyView and storyClick take positional ids, tracking.setSource returns void, and PushEvent is delivered, opened, clicked, closed
* **sdk:** the namespaces' errors are SdkException with new codes; ready completes only once the shop is ready and fails with shopBlocked; tracking calls complete once the queue took the event; the default stream is flutter; push events go to track/delivered and track/opened; profile updates are checked before they are sent; iOS 15 is required. See "Migrating to 2.0" in the README.





## [1.6.4](https://github.com/rees46/flutter-sdk/compare/v1.6.3...v1.6.4) (2026-11-13)


### Bug Fixes

* **android:** the profile sends the advertising id as google_advertising_id; the API has no advertising_id and dropped it silently ([a12a8af](https://github.com/rees46/flutter-sdk/commit/a12a8af510c50c75bee6b2aeda336b5e35ed241a))
* **sdk:** native Android SDK 2.49.0 and iOS SDK 3.37.3 with the fixes checked against the live API: instant search merchants, push click attribution, profile dates, search filters, timeouts, APNs pushes and subscriptions ([d2b0b3c](https://github.com/rees46/flutter-sdk/commit/d2b0b3c1217af62854296549b0e7479e2668434f))





## [1.6.3](https://github.com/rees46/flutter-sdk/compare/v1.6.2...v1.6.3) (2026-11-12)


### Bug Fixes

* **sdk:** native Android SDK 2.48.0 and iOS SDK 3.37.2 with the fixes from the SDK audit ([585b4de](https://github.com/rees46/flutter-sdk/commit/585b4dee52446efed5f9defa5a0b934770e2911f))
* **sdk:** on Android getProductInfo and getProductsList end in an error when the native call fails, instead of never completing ([04ae29f](https://github.com/rees46/flutter-sdk/commit/04ae29fa5db65df883fde4f45e624ae1057f3d2b))
* **sdk:** on iOS instant search is the native suggest, not the full search, and a category answer carries the facets and the price range ([c059394](https://github.com/rees46/flutter-sdk/commit/c059394e74c43767879a090188c9d16ab4b95dce))
* **sdk:** REES46.initialize no longer leaves a failed native init as an unhandled error; the handle's ready gives its outcome ([5caf286](https://github.com/rees46/flutter-sdk/commit/5caf2869a98f37bdb1b1fb9faa10dbb3d026c554))





## [1.6.2](https://github.com/rees46/flutter-sdk/compare/v1.6.1...v1.6.2) (2026-11-10)


### Bug Fixes

* **ios:** a products list carries its categories on iOS, a listing category keeps its parent on Android, and the plugin asks for notification permission only with autoSendPushToken, as the native SDK does ([5ef2bc6](https://github.com/rees46/flutter-sdk/commit/5ef2bc6d7242f93a311218501e5b347fc6ff27cc))
* **sdk:** native iOS SDK 3.37.1, which keeps the device's A/B segment across launches ([c8dd210](https://github.com/rees46/flutter-sdk/commit/c8dd210567c356f7e7314d4e3443bea3a81177ac))





## [1.6.1](https://github.com/rees46/flutter-sdk/compare/v1.6.0...v1.6.1) (2026-11-10)


### Bug Fixes

* **ios:** the plugin imports the SDK's Category by name instead of qualifying it with the module, so it builds where the module and the SDK's facade enum share a name ([1cf2db7](https://github.com/rees46/flutter-sdk/commit/1cf2db7f5c3ea358e27c047e2d21aa13c3ee2c27))





# [1.6.0](https://github.com/rees46/flutter-sdk/compare/v1.5.0...v1.6.0) (2026-11-09)


### Bug Fixes

* **ios:** products list sends a discount only when there is one ([31b0906](https://github.com/rees46/flutter-sdk/commit/31b0906ead574365f9cc66e8baed86e40e8c6b76))
* **ui:** a discount_percent badge does not take discount_formatted ([59c6db5](https://github.com/rees46/flutter-sdk/commit/59c6db54412feaff99221e6087d34c4734d90bd0))
* **ui:** a request in flight can no longer block its cache key ([50e03fd](https://github.com/rees46/flutter-sdk/commit/50e03fd40956b41fbb17093a94706ee0e049958c))
* **ui:** badge text stays on one line ([185f26c](https://github.com/rees46/flutter-sdk/commit/185f26c7274b40bef29d315a2522ee14b7387530))
* **ui:** cache keys encode params, answers age on a monotonic clock ([8fb7b07](https://github.com/rees46/flutter-sdk/commit/8fb7b07c7d528973f251a4eef4073e59709e9519))
* **ui:** card prices and the narrow list card's button wrap instead of shrinking ([04fb31c](https://github.com/rees46/flutter-sdk/commit/04fb31c76036a2829b7da76a6fa56abf656d1634))
* **ui:** carousel dots are off by default ([f646caf](https://github.com/rees46/flutter-sdk/commit/f646caf06eb2f74f2daf400817702efb00029e9d))
* **ui:** discount badge only for a positive discount ([3564f2f](https://github.com/rees46/flutter-sdk/commit/3564f2f71ea107329b81398d7d4ab014968c08a5))
* **ui:** filters keep the title and buttons in place while sections scroll ([4890257](https://github.com/rees46/flutter-sdk/commit/489025791519b067aecc8318a3c996e4a2a67129))
* **ui:** load controller ignores load, retry and reset after dispose ([5da6069](https://github.com/rees46/flutter-sdk/commit/5da60692fbaf1bfb20f64ec8f162dcfa4bbd475f))
* **ui:** no results count above a failed first page ([a2c886d](https://github.com/rees46/flutter-sdk/commit/a2c886d3bc6b4a1f511c8d3fd2403ff71abbba70))
* **ui:** popups v3 keep to their design in a dark system theme — the consent checkbox takes the form's colors, kit blocks the theme of the popup's background; a link the host opened itself closes the popup without close ([54bfbf9](https://github.com/rees46/flutter-sdk/commit/54bfbf9787aec672eb4aa99beafac5f8f597ad2c))
* **ui:** search results always offer a retry after an error ([f292a7d](https://github.com/rees46/flutter-sdk/commit/f292a7dbdaac5bce9ec8788d428726eb60a186c2))
* **ui:** text blocks stand on y_offset inside the slide area, like polls ([c6e55bf](https://github.com/rees46/flutter-sdk/commit/c6e55bf10c172d26aa8970604f5974578b53d436))


### Features

* **example:** a tic-tac-toe mini-game the link rees46flutter://game (or the native demos' rees46://game) opens from outside, a popup or a story; trigger popups keep off it; [#185](https://github.com/rees46/flutter-sdk/issues/185) in the header's popup menu ([bcca0f9](https://github.com/rees46/flutter-sdk/commit/bcca0f93875eaae3d33945b367bcdfdb694a8526))
* **example:** API, UI Kit and Shop are bottom tabs ([48e6857](https://github.com/rees46/flutter-sdk/commit/48e68579821f324e030037c2e165aaf5d72dc0ff))
* **example:** category runs on the kit's category screen, with sorting and facet titles ([b6c2c86](https://github.com/rees46/flutter-sdk/commit/b6c2c861f5c75d8f4cba24157704ff064fb131f9))
* **example:** demo shop card mapper and add-to-cart helper ([343bf44](https://github.com/rees46/flutter-sdk/commit/343bf446de9aeddb7fd81630b416eb6c3798516a))
* **example:** demo shop category screen with paging and retry ([284c421](https://github.com/rees46/flutter-sdk/commit/284c42162a2f19cdda6cbd39aedb3f69d596c152))
* **example:** demo shop home and its entry on the main page ([540657c](https://github.com/rees46/flutter-sdk/commit/540657c85b548ae107047c8ae7b6412bad3d2ac5))
* **example:** demo shop product screen with similar products ([6c4e459](https://github.com/rees46/flutter-sdk/commit/6c4e459d134c2db117c73275a91ed65c5e070780))
* **example:** demo shop search screen on the kit results screen ([852170d](https://github.com/rees46/flutter-sdk/commit/852170d17ab9a6d861e918ce8ea84ff6d0724afd))
* **example:** live recommender blocks of the demo shop in Blocks ([721cccc](https://github.com/rees46/flutter-sdk/commit/721cccc413c830e58e9e2b5a533b5a06a065a6c3))
* **example:** one shop layout on all platforms, search behind a header button, a header menu shows demo popups by hand ([e96d461](https://github.com/rees46/flutter-sdk/commit/e96d461ab7d7f770bb7dead8e15115b1f0a57df0))
* **example:** popups v3 on in both demos, screens report themselves, popup products open in the shop ([94c78c6](https://github.com/rees46/flutter-sdk/commit/94c78c6bd753b8ca00efde2b1461b8bfce7b6919))
* **example:** product page has the shop's search on top and similar, bought-with and popular blocks ([12a1bb1](https://github.com/rees46/flutter-sdk/commit/12a1bb10fa22d04eedc29e0a9504d95b256bf384))
* **example:** shop home takes its categories from the listing ([fac66dd](https://github.com/rees46/flutter-sdk/commit/fac66ddd81c38a8b303301d6e7a0fc7c7581ed77))
* **example:** shop-only variant, its home stories on API v3 with sharing ([6fe14ae](https://github.com/rees46/flutter-sdk/commit/6fe14ae3acd1bf08ad2621347f298b5619c14d2c))
* **example:** stories V2 polls offline showcase ([14bff3d](https://github.com/rees46/flutter-sdk/commit/14bff3d3b5e56d74f41c03a69664693f48e78e7c))
* **example:** stories V2 with sharing and deep links to a story ([e355f45](https://github.com/rees46/flutter-sdk/commit/e355f4561138cc467e3d0b46622fb5295d97ab77))
* **ios:** bridge passes old price, discount, deeplink and facets ([818f6a1](https://github.com/rees46/flutter-sdk/commit/818f6a1debd5d74b2cb03fbf3580cb3b214b13e4))
* **sdk:** brands, colours and sizes carry product counts, product lists their categories ([024cc6e](https://github.com/rees46/flutter-sdk/commit/024cc6edf3dd2b385cd54cee1b825f5ae3fa987d))
* **sdk:** enableAutoPopupPresentation can be changed at any time, as on iOS and Android, and popups v3 follow it ([244c2bb](https://github.com/rees46/flutter-sdk/commit/244c2bbb5f8806d5ec64cb8fd35a3918d559ecf8))
* **sdk:** getCategory takes brands, locations and facet filters ([2df242f](https://github.com/rees46/flutter-sdk/commit/2df242f1a25b16261907331795e26034b596400c))
* **sdk:** native SDKs Android 2.47.0 and iOS 3.37.0; a category takes a price range and sorting, and the kit's category screen shows both ([bb40bef](https://github.com/rees46/flutter-sdk/commit/bb40befbbab91aeca5d43450840fd2a34e227e2a))
* **sdk:** products get old price, discount, deeplinks and facets ([039809e](https://github.com/rees46/flutter-sdk/commit/039809eddabdd281f0de2c7836cc7ad6f15c9799))
* **ui:** category screen shares the search results core ([3b0f44c](https://github.com/rees46/flutter-sdk/commit/3b0f44ca679773a206f269409b7c2b6158f24a24))
* **ui:** in-memory request cache for the kit's data widgets ([e8c4e2e](https://github.com/rees46/flutter-sdk/commit/e8c4e2e7a30b17d76f44191a309bdfa9a5c8e15b))
* **ui:** load state with retry for the kit's data widgets ([45b36f2](https://github.com/rees46/flutter-sdk/commit/45b36f29b4cec7e9bc425c97b3b038edd350ce2d))
* **ui:** one mapper from SDK products to the kit product ([6c7d374](https://github.com/rees46/flutter-sdk/commit/6c7d374e92ef37440d7429d6ec63a4779544b4ea))
* **ui:** PersonalizationRecommenderBlock loads its own products ([76c1628](https://github.com/rees46/flutter-sdk/commit/76c1628cf4bf989376e7ede1a32db77d7f747b50))
* **ui:** polls on stories V2 slides (API v3) ([0566ac5](https://github.com/rees46/flutter-sdk/commit/0566ac5ca5975114f586803a8f123fa636ed293e))
* **ui:** popups v3 — native rendering of the new popup builder's designs ([f301a7c](https://github.com/rees46/flutter-sdk/commit/f301a7c0ddc3bb698e793ad3450306028c1fb99b))
* **ui:** products block title is optional, rating behind showRating ([5620fb2](https://github.com/rees46/flutter-sdk/commit/5620fb22353b2cb165bc66ab99b7f357e4b88c5e))
* **ui:** request cache can peek a fresh answer synchronously ([4a06e57](https://github.com/rees46/flutter-sdk/commit/4a06e574ccb3992bdf33cafd02509820e1be2e90))
* **ui:** search results show a failed page and retry it ([e18e7f8](https://github.com/rees46/flutter-sdk/commit/e18e7f8461a9d55eea5ec53cf215343427a1eeba))
* **ui:** share link opens the shared slide, product campaigns too ([c590e64](https://github.com/rees46/flutter-sdk/commit/c590e644ad22de1dafa00d9c7e4eb7ab09a38e34))
* **ui:** showRating on the search results screen, off by default ([bf5ac6e](https://github.com/rees46/flutter-sdk/commit/bf5ac6e42374cacd444104ff80cf84ae209ef671))
* **ui:** stories polls restyled to the reference — frosted card, lettered options, results header and vote count ([6ba1549](https://github.com/rees46/flutter-sdk/commit/6ba1549be7d06b59fd616dfabd021c585b8b50da))
* **ui:** stories V2 share button and opening a campaign by link over API v3 ([b47e50c](https://github.com/rees46/flutter-sdk/commit/b47e50c736108b4057cba1881dc435019e0ad717))
* **ui:** the card button of a recommender block sets the source too ([b3dd3bc](https://github.com/rees46/flutter-sdk/commit/b3dd3bc4f890f7f0849e5084f3384a991de4eec3))
* **ui:** the UI kit opens to apps from package:rees46_sdk/rees46_sdk.dart; popups v3 and stories over API v3 move behind their own src barrel ([dcaf5f5](https://github.com/rees46/flutter-sdk/commit/dcaf5f50c27eadd73de759516d4510c16f49ff11))





# [1.5.0](https://github.com/rees46/flutter-sdk/compare/v1.4.0...v1.5.0) (2026-10-27)


### Features

* **popups:** one handler for the popups of every shop, one popup on screen across shops ([8945d3a](https://github.com/rees46/flutter-sdk/commit/8945d3afd89afdc0f372039fb0c593d790696ca8))





# [1.4.0](https://github.com/rees46/flutter-sdk/compare/v1.3.0...v1.4.0) (2026-10-26)


### Bug Fixes

* **ios:** native SDK 3.36.1 ([0590a08](https://github.com/rees46/flutter-sdk/commit/0590a08a978c82082b9f0b09851b29e83464dfcd))


### Features

* **ios:** plugin builds through Swift Package Manager ([cd86a05](https://github.com/rees46/flutter-sdk/commit/cd86a05f4ed2d48ddf2e031a55c8637428a8533b))





# [1.3.0](https://github.com/rees46/flutter-sdk/compare/v1.2.1...v1.3.0) (2026-10-20)


### Bug Fixes

* **android:** native SDK v2.45.0 ([4bf0666](https://github.com/rees46/flutter-sdk/commit/4bf0666f109fce095f4b5273d41010cf136262ba))


### Features

* **popups:** server popups over the root navigator, configurable UI theme ([ca28cd8](https://github.com/rees46/flutter-sdk/commit/ca28cd809f31b07929a62c9728a3f8f0430f89c5))





## [1.2.1](https://github.com/rees46/flutter-sdk/compare/v1.2.0...v1.2.1) (2026-10-15)


### Bug Fixes

* **android:** native SDK v2.42.0 ([80868b6](https://github.com/rees46/flutter-sdk/commit/80868b6eb1a3198a301cf7377f315b343626f5b5))





# [1.2.0](https://github.com/rees46/flutter-sdk/compare/v1.1.0...v1.2.0) (2026-10-14)


### Bug Fixes

* **android:** enableAutoPopupPresentation reaches the native SDK ([3e1f2c3](https://github.com/rees46/flutter-sdk/commit/3e1f2c3d758bcbd290723589db25e44389fc7ae7))
* **android:** full search returns the server response whole ([bfd52fa](https://github.com/rees46/flutter-sdk/commit/bfd52fa4f7eeddf1b04c19ef1c46e3446fee5bf5))
* **deps:** build against Android SDK 2.39.0 and iOS SDK 3.34.0 ([07af627](https://github.com/rees46/flutter-sdk/commit/07af627b80b376a4db67119160af1c1dafeeb71d))
* **ios:** a search page becomes the right offset ([1efc10d](https://github.com/rees46/flutter-sdk/commit/1efc10de489121898ad09ec4e00f276d7121fabf))
* **ui:** a carousel product closes the stories viewer with the sheet open ([644e6b7](https://github.com/rees46/flutter-sdk/commit/644e6b7d31856b1b527edb4b4ed9d2a1691e9cd0))
* **ui:** a stories button without a link keeps the viewer open ([f672df4](https://github.com/rees46/flutter-sdk/commit/f672df4dc24381d487e804b48ffdc4728d02a789))
* **ui:** a stories controller handed to a loaded block runs its queued open ([653b383](https://github.com/rees46/flutter-sdk/commit/653b383688ad8e45fed8c60aec08300b87dbc790))
* **ui:** a story restart seeks only a ready video ([3e6b9b6](https://github.com/rees46/flutter-sdk/commit/3e6b9b688fd727597573715c5cb040598843a512))
* **ui:** a viewed story's ring is solid ([ddc7db7](https://github.com/rees46/flutter-sdk/commit/ddc7db734d75c35878a01d0e27affecbe267bb53))
* **ui:** cards in a row share a baseline, loader replaces count and load more, dark fallback ([e3f38d9](https://github.com/rees46/flutter-sdk/commit/e3f38d991bb7ed500cb3d78cde4d14fd20eb3189))
* **ui:** filter edits survive a rebuild of the results screen ([c7639b7](https://github.com/rees46/flutter-sdk/commit/c7639b70276ceaa055cdd211dcf87f58b9608b6d))
* **ui:** follow the design file — button radii, LG height, input fill, loader slot ([17c3203](https://github.com/rees46/flutter-sdk/commit/17c3203a6380e618bbf4911a533521dab3416f87)), closes [#F2F2F2](https://github.com/rees46/flutter-sdk/issues/F2F2F2)
* **ui:** in-app popup cross, buttons and shadow as in the finished design ([9208d03](https://github.com/rees46/flutter-sdk/commit/9208d031a1449906ded36e601b11e1ab4bf54e7e))
* **ui:** restarting a story slide keeps its media and tracking ([bc5fbed](https://github.com/rees46/flutter-sdk/commit/bc5fbed8017425247d90323d62992368f5092792))
* **ui:** search results show "no results" only when there are none ([ed98135](https://github.com/rees46/flutter-sdk/commit/ed981356b672b3951251992c2bf48aa67192556b))
* **ui:** ship the icon assets from the package root so they bundle ([f433825](https://github.com/rees46/flutter-sdk/commit/f4338257cc56047132db3ce1f4b023bd8484932b))
* **ui:** stories controller queues open, turns the open viewer, waits for the SDK ([ece5bdc](https://github.com/rees46/flutter-sdk/commit/ece5bdcd05be5babe29d11edf9115dae41ce55f8))
* **ui:** stories drop promoToastPosition, the toast is always on top ([e6af726](https://github.com/rees46/flutter-sdk/commit/e6af726fd1377046048cd9f07b71f805a2da58bd))
* **ui:** stories readiness and retry timers freeze in the background ([fe0c4db](https://github.com/rees46/flutter-sdk/commit/fe0c4dbf532ee6078daf6a88e10c013bfe7db62a))
* **ui:** stories seen slides read back over the bridge without a failing cast ([a97de07](https://github.com/rees46/flutter-sdk/commit/a97de07befcd4f1c9e792104d64922bbfcfeb3f0))
* **ui:** stories show() reports an empty block ([f7a0164](https://github.com/rees46/flutter-sdk/commit/f7a0164c96a8b195bc9500063cdcd673a3fe42a1))
* **ui:** stories v2 drop repeated story ids ([97cb2e3](https://github.com/rees46/flutter-sdk/commit/97cb2e3be80d04eb8a3295dcbcb3f8d8b5bc8eee))
* **ui:** stories v2 follow the shared rules ([30763a3](https://github.com/rees46/flutter-sdk/commit/30763a32324fb8e65c2d10b43013a4cd7e5a341d)), closes [#1A1A1](https://github.com/rees46/flutter-sdk/issues/1A1A1)
* **ui:** stories v2 product card shows the promo code of the slide's text block ([edfd13f](https://github.com/rees46/flutter-sdk/commit/edfd13f0a90794ae7c5c8080f6ec560cf22efeb9))
* **ui:** stories v2 product picture no longer opens the product, taps on it page the story ([17936b4](https://github.com/rees46/flutter-sdk/commit/17936b4deac00d84078c0479179a141b598cdbdc))
* **ui:** stories video plays from the network while the cache fills ([e8a8102](https://github.com/rees46/flutter-sdk/commit/e8a8102eaac5c0f0798efa1b7d2c1f67a07ce008))
* **ui:** story text line spacing follows the nearest preset ([3bb7d34](https://github.com/rees46/flutter-sdk/commit/3bb7d34a908e8f657ad1b11a2ed20f0b4ab3284c))
* **ui:** the stories cross closes the viewer with the sheet open ([054d81b](https://github.com/rees46/flutter-sdk/commit/054d81b153183a2e42d50b647b61c74afde47636))
* **ui:** the stories sound button names the current sound state ([792baf4](https://github.com/rees46/flutter-sdk/commit/792baf4ef352fc024de3fa0733ab1b7121825ef7))
* **ui:** tokens follow the design file's variables again ([7ab98d5](https://github.com/rees46/flutter-sdk/commit/7ab98d573b621c4b2ca5d277b286985d1947c540)), closes [#F2F2F2](https://github.com/rees46/flutter-sdk/issues/F2F2F2) [#0D0D0](https://github.com/rees46/flutter-sdk/issues/0D0D0) [#1A1A1](https://github.com/rees46/flutter-sdk/issues/1A1A1) [#0D0D0](https://github.com/rees46/flutter-sdk/issues/0D0D0)


### Features

* **example:** appearance switch on the UI Kit screen ([7eb2b16](https://github.com/rees46/flutter-sdk/commit/7eb2b16f7ea8b8967fddfaafd12c5535f57896ea))
* **example:** catalogue empty state in the UI Kit pane ([4d97609](https://github.com/rees46/flutter-sdk/commit/4d97609e4ec9fd9a1b9603a2e7e9b8eb47b29dbd))
* **example:** catalogue exhibits laid out whole in the showcase scroll ([744586a](https://github.com/rees46/flutter-sdk/commit/744586a90715467e76ce706d0d91bee7848911b5))
* **example:** category suggestions with pictures in the instant search exhibit ([4542c49](https://github.com/rees46/flutter-sdk/commit/4542c491a2cc1775c7e3ad0433e1d7990baab081))
* **example:** dark theme wired, bundled photos, category title on the catalogue ([8e5f97b](https://github.com/rees46/flutter-sdk/commit/8e5f97b9125fd293ebc72b4dcdd311f7c1147abd))
* **example:** fullscreen in-app popup exhibits ([4027a0e](https://github.com/rees46/flutter-sdk/commit/4027a0e20e68e4c289f9d284143b8d38d505e516))
* **example:** in-app popup exhibits ([a275b21](https://github.com/rees46/flutter-sdk/commit/a275b21ea698d8aab2b8f60fda2fbbd5e372f557))
* **example:** instant search states, filters screen, card aspects in the UI Kit screen ([09f028f](https://github.com/rees46/flutter-sdk/commit/09f028f5e44c798f047629a5a647071a00a1148e))
* **example:** search tab running the live search widgets ([99a776d](https://github.com/rees46/flutter-sdk/commit/99a776dac09dfbf6d50f62c1f510978e014d5005))
* **example:** stories v2 exhibits ([cc894be](https://github.com/rees46/flutter-sdk/commit/cc894be973a9bad19825dd2c9f18cf29c1f20231))
* **example:** stories v2 round-2 exhibits ([a76ef3c](https://github.com/rees46/flutter-sdk/commit/a76ef3c2259f7c2475bc0f4aa15611c690975a38))
* **example:** stories v2 sample block with a gif story and a cover bar ([e9a5cf5](https://github.com/rees46/flutter-sdk/commit/e9a5cf58cfdf38b33850bcce2381db70c3b8784d))
* **example:** stories v2 sample product slide carries a text block promo ([32c5134](https://github.com/rees46/flutter-sdk/commit/32c51349b42313e3c839f966b40c5cae68fd9c05))
* **example:** toast and loyalty card exhibits ([9231598](https://github.com/rees46/flutter-sdk/commit/9231598fe8a21afe5592bd8017619c1493f4ff7d))
* **example:** UI Kit screen shows the design system's components and blocks ([5710346](https://github.com/rees46/flutter-sdk/commit/57103467f8495b91f00d555b7a5c9db5b0642617))
* **search:** facets, suggested queries, old price and discount through the bridge ([138cfb7](https://github.com/rees46/flutter-sdk/commit/138cfb7827dc73db2dcf3c0f9c7bb11d743995de))
* **stories:** block data through the bridge ([8672f2e](https://github.com/rees46/flutter-sdk/commit/8672f2ea1ce86b6a9aeceafdac405814c31a5d27))
* **stories:** seen slides, cache dir and audio session through the bridge ([e730f86](https://github.com/rees46/flutter-sdk/commit/e730f86fa0297ef9659b493ec65059fb723e346c))
* **ui:** card tap, product tap passthrough, title button toggles, rows without images ([971d4cc](https://github.com/rees46/flutter-sdk/commit/971d4cc834204b35bc5c5b1c24b39fed26a6171b))
* **ui:** design system tokens and base components ([2da82f1](https://github.com/rees46/flutter-sdk/commit/2da82f1ae42087e9a0da6253a25e2d34e816c7d6))
* **ui:** empty state in the catalogue ([48e833b](https://github.com/rees46/flutter-sdk/commit/48e833bdeecf186190c64e9f3a802da0045cee4e))
* **ui:** in-app popup widget ([e157e90](https://github.com/rees46/flutter-sdk/commit/e157e90f63f3ca0280a354db5f89ebf9388a2f61))
* **ui:** instant search and filters screens, text link ([6cb4a4d](https://github.com/rees46/flutter-sdk/commit/6cb4a4d128195ea0c4a54c8973ae58f76656d518))
* **ui:** instant search field and search results screen bound to the SDK ([c0f50a7](https://github.com/rees46/flutter-sdk/commit/c0f50a7a7959340703bf23ff07f7bbde1c6720f6))
* **ui:** keep the design system out of the package barrel until release ([0ce2708](https://github.com/rees46/flutter-sdk/commit/0ce2708664100a75d725188e417f24341a3daec8))
* **ui:** PersonalizationTheme extension so a host can rebrand the design system ([9833d40](https://github.com/rees46/flutter-sdk/commit/9833d40d0fc221dd5e9891c8cc2d6bae3d594de7))
* **ui:** price bounds as placeholders in the search filters ([7bdd4a3](https://github.com/rees46/flutter-sdk/commit/7bdd4a342277e4d6d4c628dac8a955d597df957f))
* **ui:** product card follows the image aspect, carousel old price 16/24 ([a35f351](https://github.com/rees46/flutter-sdk/commit/a35f35141e02a2aa3597a211624c634ae78f277c))
* **ui:** product card, product image and favorites badge ([6c41f9a](https://github.com/rees46/flutter-sdk/commit/6c41f9ab1bec275e98e965d5909bd4a868244c4a)), closes [#E51919](https://github.com/rees46/flutter-sdk/issues/E51919)
* **ui:** product lists and recommender block ([e8046f6](https://github.com/rees46/flutter-sdk/commit/e8046f6f6562ae9b4a9652a128da2e4ee5cde595))
* **ui:** search suggestions and catalogue screen, plus the arrow-rotate-cw icon ([609172c](https://github.com/rees46/flutter-sdk/commit/609172c1a3f96dfbe33500945efb97eb657b0e1e))
* **ui:** stories playback state machine ([023cffa](https://github.com/rees46/flutter-sdk/commit/023cffa8cf7e8afe6fff5bc153c80653316cdf9d))
* **ui:** stories seen store and sound state ([fd1bdae](https://github.com/rees46/flutter-sdk/commit/fd1bdaeeead90b08288516f64a9e969ce6ab715b))
* **ui:** stories v2 components ([d813ac1](https://github.com/rees46/flutter-sdk/commit/d813ac155e0208a7857b920032e57cff4f08f837))
* **ui:** stories v2 loads images itself, a gif off the slide stays on its first frame ([0b84eac](https://github.com/rees46/flutter-sdk/commit/0b84eac3014176cf79ee261e5c7acdd194ef6df2))
* **ui:** stories v2 plays gif slides for at least one loop and pauses them with the slide ([c324d27](https://github.com/rees46/flutter-sdk/commit/c324d279facf51730c4b38583f77f9049eead284))
* **ui:** stories v2 reads gif frame delays and loop length ([debbfd8](https://github.com/rees46/flutter-sdk/commit/debbfd854cae5ec51e92669acb3499d87717e4c0))
* **ui:** stories v2 viewer and widget ([973cddd](https://github.com/rees46/flutter-sdk/commit/973cddd1c7fd4ac075e3186d47532bd174301436))
* **ui:** stories v2 viewer and widget on the shared rules ([75ee846](https://github.com/rees46/flutter-sdk/commit/75ee846b5eb743ab4fe6fcba4e10159b12b41911))
* **ui:** toast and loyalty card ([2439d65](https://github.com/rees46/flutter-sdk/commit/2439d65312e956fb2a2d73fa9c0400a334f53bf5))
* **ui:** video cache for stories ([50721ac](https://github.com/rees46/flutter-sdk/commit/50721ac89b5b8b8270083aac3d5c1614540d11b2))


### Performance Improvements

* **ui:** the catalogue builds only the cards on screen ([6151cac](https://github.com/rees46/flutter-sdk/commit/6151cacf1a7198609e81c59289806790b9283795))





# [1.1.0](https://github.com/rees46/flutter-sdk/compare/v1.0.0...v1.1.0) (2026-10-14)


### Features

* **subscriptions:** manage subscriptions for every channel ([abaa645](https://github.com/rees46/flutter-sdk/commit/abaa6457e13c6de90ae7dfacbf2ce603d3679987))





# [1.0.0](https://github.com/rees46/flutter-sdk/compare/v0.4.0...v1.0.0) (2026-09-07)


### Bug Fixes

* **tracking:** let syncCart and syncFavorites report an empty collection ([a4b54aa](https://github.com/rees46/flutter-sdk/commit/a4b54aaf17624782c0a4264544a0e59a8b46de95))


* refactor(sdk)!: spell the facade REES46 ([d6678d6](https://github.com/rees46/flutter-sdk/commit/d6678d669727b8cd996034ad642fcd0ea87b41b8))


### BREAKING CHANGES

* `Rees46` and friends are now `REES46`.





# [0.4.0](https://github.com/rees46/flutter-sdk/compare/v0.3.0...v0.4.0) (2026-09-03)


### Features

* **tracking:** bridge gift_package through to the natives ([f2faec8](https://github.com/rees46/flutter-sdk/commit/f2faec8240da7d7a09fe4f2c3c04d4837aa4b2bd))





# [0.3.0](https://github.com/rees46/flutter-sdk/compare/v0.2.0...v0.3.0) (2026-09-02)


### Bug Fixes

* **ci:** tag only the commit that bumps the version, sync only on release ([6906a03](https://github.com/rees46/flutter-sdk/commit/6906a031038c082cb7bea541e777830f6f694426))
* **tracking:** follow the native namespace rename and widen the source set ([d366b79](https://github.com/rees46/flutter-sdk/commit/d366b7916b2d38f87e20038d40ffffc104e02e34))


### Features

* **tracking:** bridge the standard events to the tracking namespace ([cae82df](https://github.com/rees46/flutter-sdk/commit/cae82df104f584be850487950eec27a39bb6e79e))





# [0.2.0](https://github.com/rees46/flutter-sdk/compare/v0.1.1...v0.2.0) (2026-08-17)


### Features

* **sdk:** multi-instance support — Rees46 facade, shop-aware push, demo ([77670a3](https://github.com/rees46/flutter-sdk/commit/77670a32c43210fda488cc9be3cc0a1e6c77fed5))





## [0.1.1](https://github.com/rees46/flutter-sdk/compare/v0.1.0...v0.1.1) (2026-08-05)


### Bug Fixes

* **ci:** tag from whatever branch the repo calls its trunk ([d8d1c03](https://github.com/rees46/flutter-sdk/commit/d8d1c0388112e8aa28f9916cb88f0dbcc4b7f4e7))





# [0.1.0](https://github.com/rees46/flutter-sdk/compare/v0.0.3...v0.1.0) (2026-07-07)


### Bug Fixes

* display incoming push notifications on Android ([6040922](https://github.com/rees46/flutter-sdk/commit/6040922493acff968292dba43e18083ab757148f))
* **push:** resolve notification small icon from the host app, not REES46 ([5fbb549](https://github.com/rees46/flutter-sdk/commit/5fbb549229fb24a2aa86786b1cce33caa072a207))
* tolerate string-encoded numbers in API response models ([a52c3f1](https://github.com/rees46/flutter-sdk/commit/a52c3f1a193c3775204a114cb127434cc9446c8a))


### Features

* add catalog read methods (profile, product counters, category, collection) ([6014a39](https://github.com/rees46/flutter-sdk/commit/6014a39667c554dad533d0c7836f5ee5d5418d3a))
* add loyalty methods (joinLoyalty, getLoyaltyStatus) ([4199f02](https://github.com/rees46/flutter-sdk/commit/4199f02bc9ef0d5305c9f5aadddfb8d89ac1ee3d))





## 0.0.3

* Fix automated publishing (configure pub.dev OIDC credential in CI).

## 0.0.2

* Add MIT license.

## 0.0.1

* Initial release: Flutter plugin wrapping the REES46 native Android and iOS
  SDKs via a Pigeon bridge.
* APIs: initialization, event tracking, purchase tracking, recommendations,
  product info, products list, blank/instant/full search, profile, and push
  token handling.
