import XCTest

final class BMusicUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(_ arguments: [String] = []) {
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        app.launchArguments = (arguments.contains("-BMusicBarMode") ? [] : ["-BMusicBarMode", "floating"]) + arguments
        app.launch()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private var usesSidebar: Bool {
        !app.tabBars.firstMatch.waitForExistence(timeout: 3)
    }

    private func go(to title: String, identifier: String) {
        if usesSidebar {
            let row = element("sidebar.\(identifier)")
            if !row.waitForExistence(timeout: 2) {
                let toggle = app.buttons.matching(NSPredicate(
                    format: "identifier == 'ToggleSidebar' OR label IN {'Show Sidebar', '显示边栏'}")).firstMatch
                if toggle.exists {
                    toggle.tap()
                }
            }
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            row.tap()
        } else {
            app.tabBars.buttons[title].tap()
        }
    }

    private func waitForValue(_ element: XCUIElement, _ expected: String?, timeout: TimeInterval = 3) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if element.value as? String == expected {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return false
    }

    private func back(from title: String) {
        let bar = app.navigationBars[title]
        let back = bar.buttons.matching(NSPredicate(format: "label IN {'我的', 'Back', '返回'}")).firstMatch
        (back.exists ? back : bar.buttons.element(boundBy: 0)).tap()
    }

    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testVisitsEveryPlace() {
        launch()
        XCTAssertTrue(element("settings").waitForExistence(timeout: 10), "home should show the settings button")
        snapshot("首页")

        go(to: "精选", identifier: "featured")
        XCTAssertTrue(element("discover.tabs").waitForExistence(timeout: 5))
        snapshot("精选")

        if usesSidebar {
            go(to: "播客", identifier: "podcast")
        } else {
            go(to: "我的", identifier: "mine")
            let podcast = element("library.podcast")
            XCTAssertTrue(podcast.waitForExistence(timeout: 5))
            podcast.tap()
        }
        XCTAssertTrue(element("page.podcast").waitForExistence(timeout: 5))
        snapshot("播客")
        if !usesSidebar {
            back(from: "播客")
        }

        go(to: "搜索", identifier: "search")
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        snapshot("搜索")

        go(to: "我的", identifier: "mine")
        XCTAssertTrue(element("library.profile").waitForExistence(timeout: 5) || element("signIn").exists
            || element("account").exists)
        XCTAssertTrue(element("library.downloads").waitForExistence(timeout: 5))
        XCTAssertTrue(element("library.local").exists)
        snapshot("我的")
    }

    func testOpensLibraryPages() {
        launch()
        go(to: "我的", identifier: "mine")
        let downloads = element("library.downloads")
        XCTAssertTrue(downloads.waitForExistence(timeout: 5))
        downloads.tap()
        XCTAssertTrue(app.navigationBars["下载管理"].waitForExistence(timeout: 5))
        snapshot("下载管理")
        back(from: "下载管理")

        let local = element("library.local")
        XCTAssertTrue(local.waitForExistence(timeout: 5))
        local.tap()
        XCTAssertTrue(app.navigationBars["本地音乐"].waitForExistence(timeout: 5))
        snapshot("本地音乐")
        back(from: "本地音乐")

        let recognize = element("library.recognize")
        XCTAssertTrue(recognize.waitForExistence(timeout: 5))
        recognize.tap()
        XCTAssertTrue(element("recognize.toggle").waitForExistence(timeout: 5))
        snapshot("听歌识曲")
        app.buttons["关闭"].firstMatch.tap()
        XCTAssertTrue(element("recognize.toggle").waitForNonExistence(timeout: 5))
    }

    func testRecognizesSystemAudio() throws {
        launch(["-BMusicFakeBroadcast", "演员 薛之谦"])
        go(to: "我的", identifier: "mine")
        let recognize = element("library.recognize")
        XCTAssertTrue(recognize.waitForExistence(timeout: 5))
        recognize.tap()
        XCTAssertTrue(element("recognize.toggle").waitForExistence(timeout: 5))
        app.buttons["系统声音"].firstMatch.tap()
        element("recognize.toggle").tap()
        let status = element("recognize.status")
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        snapshot("识别系统声音-等待")
        let found = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '找到'")).firstMatch
        let missed = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '没有'")).firstMatch
        let deadline = Date().addingTimeInterval(150)
        while Date() < deadline && !found.exists && !missed.exists {
            sleep(2)
        }
        snapshot("识别系统声音-结果")
        XCTAssertFalse(missed.exists, "the recognizer did not name the song: \(status.label)")
        XCTAssertTrue(found.exists, "nothing was recognized in time: \(status.label)")
        XCTAssertTrue(app.staticTexts["演员"].firstMatch.exists, "演员 is not among the matches")
        app.buttons["麦克风"].firstMatch.tap()
    }

    func testConversationOwnsTheBottom() throws {
        for mode in UIDevice.current.userInterfaceIdiom == .pad ? ["floating", "docked"] : ["docked"] {
            app.terminate()
            launch(["-BMusicBarMode", mode, "-BMusicLocalTone", "-BMusicRoute", "thread:1"])
            let field = element("thread.field")
            XCTAssertTrue(field.waitForExistence(timeout: 10), "\(mode): no composer")
            sleep(1)
            let bar = element("miniPlayer")
            XCTAssertFalse(bar.exists && bar.isHittable, "\(mode): the player bar shows in the conversation")
            let tabs = app.tabBars.firstMatch
            XCTAssertFalse(tabs.exists && tabs.isHittable, "\(mode): the tab bar shows in the conversation")
            let window = app.windows.firstMatch.frame
            XCTAssertGreaterThan(field.frame.maxY, window.maxY - 110, "\(mode): the composer is not at the bottom")
            XCTAssertFalse(element("thread.send").isEnabled, "\(mode): send is on with nothing to send")
            field.tap()
            field.typeText("你好")
            XCTAssertTrue(element("thread.send").isEnabled, "\(mode): send stays off with text")
            snapshot("私信-\(mode)")
            back(from: "私信测试")
            XCTAssertTrue(bar.waitForExistence(timeout: 5), "\(mode): the player bar did not come back")
            if UIDevice.current.userInterfaceIdiom == .phone {
                XCTAssertTrue(tabs.waitForExistence(timeout: 5) && tabs.isHittable, "\(mode): the tab bar did not come back")
            }
        }
    }

    func testSwitchesThemes() {
        launch(["-BMusicPlace", "mine", "-BMusicRoute", "settings"])
        let plain = element("theme.简约")
        XCTAssertTrue(plain.waitForExistence(timeout: 10))
        for name in ["浅色", "深色", "Iridium 浅色", "Iridium 深色"] {
            let card = element("theme.\(name)")
            if card.exists {
                card.tap()
                XCTAssertTrue(card.isSelected, "\(name) should be chosen")
                snapshot("主题-\(name)")
            }
        }
        plain.tap()
        XCTAssertTrue(plain.isSelected)
    }

    func testLoginSheetSwitchesMethods() throws {
        launch()
        go(to: "我的", identifier: "mine")
        let row = element("library.profile").waitForExistence(timeout: 5) ? element("library.profile") : element("signIn")
        guard row.exists, row.label.contains("未登录") || row.identifier == "signIn" else {
            throw XCTSkip("already signed in")
        }
        row.tap()
        XCTAssertTrue(element("login.methods").waitForExistence(timeout: 5))
        XCTAssertEqual(element("login.methods").buttons.count, 3)
        XCTAssertFalse(app.staticTexts["其他登录方式"].exists, "the other sign-in ways are back")
        snapshot("登录-验证码")

        let phone = element("login.phone")
        XCTAssertTrue(phone.waitForExistence(timeout: 3))
        XCTAssertFalse(element("login.submit").isEnabled, "nothing typed yet")
        phone.tap()
        phone.typeText("1380000")
        XCTAssertFalse(element("login.submit").isEnabled, "a code is still missing")

        element("login.methods").buttons["密码"].tap()
        XCTAssertTrue(element("login.password").waitForExistence(timeout: 3))
        snapshot("登录-密码")

        element("login.close").tap()
        XCTAssertTrue(element("login.methods").waitForNonExistence(timeout: 5))
    }

    func testSettingsOpenAndToggle() {
        launch()
        let settings = element("settings")
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(element("settings.quality").waitForExistence(timeout: 5))
        let fade = app.switches["音乐淡入淡出"].firstMatch
        XCTAssertTrue(fade.exists)
        let knob = fade.switches.firstMatch.exists ? fade.switches.firstMatch : fade
        let before = fade.value as? String
        knob.tap()
        XCTAssertTrue(waitForValue(fade, before == "1" ? "0" : "1"))
        knob.tap()
        XCTAssertTrue(waitForValue(fade, before))
        let style = element("settings.barStyle")
        if UIDevice.current.userInterfaceIdiom == .pad {
            for _ in 0..<6 where !style.exists {
                app.swipeUp()
            }
            XCTAssertTrue(style.exists, "the iPad lost the bar style")
        } else {
            app.swipeDown()
            for _ in 0..<6 {
                XCTAssertFalse(style.exists, "a phone offers a bar style")
                app.swipeUp()
            }
        }
        snapshot("设置")
    }

    func testSearchFindsSongs() throws {
        launch()
        go(to: "搜索", identifier: "search")
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("晴天\n")
        XCTAssertTrue(element("search.kinds").waitForExistence(timeout: 5))
        let firstSong = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'song.'"))
            .firstMatch
        guard firstSong.waitForExistence(timeout: 20) else {
            throw XCTSkip("NetEase search did not answer (offline?)")
        }
        snapshot("搜索结果")
    }

    func testPlaysOnlineSongWithLyrics() throws {
        launch(["-BMusicLyricMode", "scroll"])
        go(to: "搜索", identifier: "search")
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("晴天 周杰伦\n")
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'song.'"))
        guard rows.firstMatch.waitForExistence(timeout: 20) else {
            throw XCTSkip("NetEase search did not answer (offline?)")
        }
        let free = rows.buttons.matching(NSPredicate(format: "label CONTAINS '、' AND NOT (label CONTAINS 'VIP')"))
            .firstMatch
        guard free.exists else {
            throw XCTSkip("no free song in the first results")
        }
        free.tap()
        let toggle = element("mini.toggle")
        guard toggle.wait(for: \.label, toEqual: "暂停", timeout: 30) else {
            throw XCTSkip("the song did not start (no playable URL for this region?)")
        }
        let sidebar = usesSidebar
        element("bar.open").tap()
        XCTAssertTrue(element("player.title").waitForExistence(timeout: 5))
        if !sidebar {
            element("player.artwork").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        let lyrics = element("lyrics")
        if lyrics.waitForExistence(timeout: 15) {
            snapshot("在线播放-歌词")
            let motion = element("lyrics.mode.motion")
            if motion.waitForExistence(timeout: 3) {
                motion.tap()
                XCTAssertTrue(element("lyrics.motion").waitForExistence(timeout: 5))
                snapshot("在线播放-动态歌词")
                element("lyrics.mode.scroll").tap()
                XCTAssertTrue(lyrics.waitForExistence(timeout: 5))
            }
        } else {
            snapshot("在线播放")
            XCTAssertTrue(element("lyrics.placeholder").exists)
        }
        element("player.toggle").tap()
        XCTAssertTrue(element("player.toggle").wait(for: \.label, toEqual: "播放", timeout: 5))
    }

    func testCommentFloorsExpand() throws {
        launch(["-BMusicPlace", "recommend", "-BMusicRoute", "comments:186016", "-BMusicPlaySearch", "id:186016"])
        let toggle = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'comment.replies.'")).firstMatch
        guard toggle.waitForExistence(timeout: 25) else {
            throw XCTSkip("comments did not load")
        }
        let composer = element("comments.composer")
        XCTAssertTrue(composer.waitForExistence(timeout: 5))
        XCTAssertTrue(composer.isHittable, "the composer is covered")
        let bar = element("bar.open")
        if bar.waitForExistence(timeout: 10) {
            XCTAssertLessThanOrEqual(composer.frame.maxY, bar.frame.minY + 1, "the composer sits under the player bar")
        }
        toggle.tap()
        let fold = app.buttons["收起回复"].firstMatch
        XCTAssertTrue(fold.waitForExistence(timeout: 20), "the floor did not open")
        sleep(3)
        snapshot("评论-楼层回复")
        fold.tap()
        XCTAssertTrue(fold.waitForNonExistence(timeout: 5))
    }

    func testSongDetailsFromPlayer() throws {
        launch(["-BMusicPlaySearch", "id:186016", "-BMusicShowPlayer"])
        XCTAssertTrue(element("player.title").waitForExistence(timeout: 15))
        let more = app.buttons["更多"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.tap()
        let details = app.buttons["歌曲详情"].firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.tap()
        XCTAssertTrue(element("player.title").waitForNonExistence(timeout: 5), "the player stayed open")
        XCTAssertTrue(app.navigationBars["歌曲详情"].waitForExistence(timeout: 10), "the song page did not open")
        snapshot("歌曲详情")
    }

    func testLyricControls() throws {
        launch(["-BMusicPlaySearch", "id:186016", "-BMusicShowPlayer", "-BMusicShowLyrics", "-BMusicLyricMode",
                "scroll", "-BMusicLyricClock", "30000"])
        let lyrics = element("lyrics")
        guard lyrics.waitForExistence(timeout: 25) else {
            throw XCTSkip("lyrics did not load")
        }
        let modes = element("lyrics.mode")
        XCTAssertTrue(modes.waitForExistence(timeout: 5))
        let window = app.windows.firstMatch.frame
        if lyrics.frame.minX > window.width * 0.3 {
            XCTAssertEqual(modes.frame.minX, lyrics.frame.minX + 16, accuracy: 1.5, "the switch is not over the lyrics")
        } else {
            XCTAssertEqual(modes.frame.midX, window.midX, accuracy: 1.5, "the switch is off centre")
        }
        snapshot("歌词-顶栏")

        let point = lyrics.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.6))
        point.press(forDuration: 0.9)
        let menu = element("lyrics.menu")
        XCTAssertTrue(menu.waitForExistence(timeout: 3), "no menu after a long press")
        let pressedY = lyrics.frame.minY + lyrics.frame.height * 0.6
        XCTAssertLessThan(abs(menu.frame.minY - pressedY), 40, "the menu is not by the finger")
        XCTAssertTrue(app.buttons["复制原文"].exists)
        snapshot("歌词-长按菜单")
        lyrics.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.95)).tap()
        XCTAssertTrue(menu.waitForNonExistence(timeout: 3), "the menu did not close")
    }

    func testDockedBarJoinsTabBar() throws {
        launch(["-BMusicBarMode", "floating", "-BMusicLocalTone", "-BMusicPlace", "featured", "-BMusicRoute",
                "playlist:3778678"])
        guard #available(iOS 26.0, *), app.tabBars.firstMatch.waitForExistence(timeout: 5) else {
            throw XCTSkip("the glass accessory is for the iOS 26 tab bar")
        }
        let open = element("bar.open")
        XCTAssertTrue(open.waitForExistence(timeout: 15), "no docked player")
        let tabBar = app.tabBars.firstMatch.frame
        XCTAssertLessThanOrEqual(open.frame.maxY, tabBar.minY + 4, "the player is not above the tab bar")
        XCTAssertTrue(element("mini.toggle").exists)
        snapshot("贴底-展开")

        let search = app.tabBars.buttons["搜索"].firstMatch
        XCTAssertTrue(search.isHittable)
        app.swipeUp()
        app.swipeUp()
        sleep(1)
        snapshot("贴底-收起")
        XCTAssertFalse(search.isHittable, "the tab bar did not shrink on the scroll")
        XCTAssertTrue(open.exists, "the player left with the scroll")
        app.swipeDown()
        app.swipeDown()

        open.tap()
        XCTAssertTrue(element("player.close").waitForExistence(timeout: 5), "the player did not open")
        element("player.close").tap()
        XCTAssertTrue(open.waitForExistence(timeout: 5))
    }

    func testDockedBarSpansWindow() throws {
        launch(["-BMusicBarMode", "docked", "-BMusicLocalTone"])
        guard usesSidebar else {
            throw XCTSkip("a phone docks the player on its tab bar")
        }
        let bar = element("miniPlayer")
        XCTAssertTrue(bar.waitForExistence(timeout: 15), "no docked bar")
        let window = app.windows.firstMatch.frame
        XCTAssertEqual(bar.frame.minX, window.minX, accuracy: 1, "the bar does not start at the window's edge")
        XCTAssertEqual(bar.frame.width, window.width, accuracy: 1, "the bar does not span the window")
        XCTAssertEqual(bar.frame.maxY, window.maxY, accuracy: 1, "the bar does not reach the bottom edge")
        let sidebar = element("sidebar")
        XCTAssertLessThanOrEqual(sidebar.frame.maxY, bar.frame.minY + 7, "the sidebar runs past the bar")
        let previous = element("mini.previous")
        let next = element("mini.next")
        XCTAssertEqual((previous.frame.midX + next.frame.midX) / 2, window.midX, accuracy: 1.5,
                       "the transport is off the window's centre")
        snapshot("贴底-iPad")

        element("bar.volume").tap()
        XCTAssertTrue(element("volume.popup").waitForExistence(timeout: 3), "the volume popup did not open")
        snapshot("贴底-音量")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        XCTAssertTrue(element("volume.popup").waitForNonExistence(timeout: 3))

        element("bar.open").tap()
        XCTAssertTrue(element("player.close").waitForExistence(timeout: 5), "the player did not open")
        element("player.close").tap()
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
    }

    func testMotionLyricsTakeTheStage() throws {
        launch(["-BMusicPlaySearch", "id:186016", "-BMusicShowPlayer", "-BMusicShowLyrics", "-BMusicLyricMode",
                "motion", "-BMusicLyricClock", "30000"])
        XCTAssertTrue(element("player.close").waitForExistence(timeout: 25))
        let window = app.windows.firstMatch.frame
        guard window.width >= 700 else {
            throw XCTSkip("a phone keeps the song and controls under the lyrics")
        }
        let stage = element("player.stage")
        guard stage.waitForExistence(timeout: 20) else {
            throw XCTSkip("the lyrics are not timed")
        }
        XCTAssertFalse(element("player.artwork").exists, "the cover stays beside motion lyrics")
        XCTAssertEqual(stage.frame.minX, window.minX + 48, accuracy: 1.5, "the lyrics do not run across the page")
        XCTAssertEqual(stage.frame.maxX, window.maxX - 48, accuracy: 1.5, "the lyrics do not run across the page")
        let previous = element("player.previous")
        let next = element("player.next")
        XCTAssertEqual((previous.frame.midX + next.frame.midX) / 2, window.midX, accuracy: 1.5,
                       "the transport is off centre")
        XCTAssertGreaterThan(previous.frame.minY, stage.frame.maxY, "the transport is not under the lyrics")
        let title = element("player.title")
        XCTAssertEqual(title.frame.minX, window.minX + 48, accuracy: 1.5, "the song is not at the row's start")
        XCTAssertEqual(title.frame.midY, previous.frame.midY, accuracy: 24, "the song is not on the transport's row")
        snapshot("动态-舞台")

        element("lyrics.mode.scroll").tap()
        XCTAssertTrue(stage.waitForNonExistence(timeout: 3), "the stage stayed for scrolling lyrics")
        if window.width > window.height * 0.9 {
            XCTAssertTrue(element("player.artwork").waitForExistence(timeout: 3), "the cover did not come back")
        }
        element("lyrics.mode.motion").tap()
        XCTAssertTrue(stage.waitForExistence(timeout: 3), "the stage did not come back")
    }

    func testLyricsSwipeBack() throws {
        launch(["-BMusicPlaySearch", "id:186016", "-BMusicShowPlayer", "-BMusicShowLyrics", "-BMusicLyricMode",
                "scroll", "-BMusicLyricClock", "30000"])
        let lyrics = element("lyrics")
        guard lyrics.waitForExistence(timeout: 25) else {
            throw XCTSkip("lyrics did not load")
        }
        guard lyrics.frame.minX < app.windows.firstMatch.frame.width * 0.3 else {
            throw XCTSkip("a wide player shows lyrics beside the cover")
        }
        let from = lyrics.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        from.press(forDuration: 0.05, thenDragTo: lyrics.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.52)))
        XCTAssertTrue(element("player.artwork").waitForExistence(timeout: 3), "the swipe did not go back to the cover")
    }

    func testMvOpensOverPlayer() throws {
        launch(["-BMusicPlaySearch", "!演员 薛之谦", "-BMusicShowPlayer", "-BMusicShowLyrics", "-BMusicLyricClock",
                "30000"])
        XCTAssertTrue(element("player.close").waitForExistence(timeout: 25))
        let more = app.buttons["更多"].firstMatch
        let watch = app.buttons["观看 MV"].firstMatch
        var found = false
        for _ in 0..<6 where !found {
            more.tap()
            found = watch.waitForExistence(timeout: 2)
            if !found {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)).tap()
                sleep(2)
            }
        }
        guard found else {
            throw XCTSkip("the song's MV is not known")
        }
        watch.tap()
        XCTAssertTrue(element("mv.close").waitForExistence(timeout: 5), "the MV did not open over the player")
        snapshot("MV-在播放页上")
        element("mv.close").tap()
        XCTAssertTrue(element("player.close").waitForExistence(timeout: 5), "closing the MV left the player")
    }

    func testChartsLoad() throws {
        launch()
        go(to: "精选", identifier: "featured")
        guard app.staticTexts["飙升榜"].firstMatch.waitForExistence(timeout: 20) else {
            throw XCTSkip("NetEase charts did not load (offline?)")
        }
        snapshot("排行榜")
    }

    func testPlaysLocalSong() {
        launch(["-BMusicLocalTone"])
        let mini = element("miniPlayer")
        XCTAssertTrue(mini.waitForExistence(timeout: 15), "the local tone should be queued")
        XCTAssertTrue(mini.staticTexts["测试音"].exists)
        let toggle = element("mini.toggle")
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: "暂停", timeout: 10), "should be playing")

        toggle.tap()
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: "播放", timeout: 5), "should be paused")
        toggle.tap()
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: "暂停", timeout: 5), "should be playing again")
        snapshot("迷你播放器")

        element("bar.open").tap()
        let title = element("player.title")
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["测试音"].exists)
        let scrubber = element("player.scrubber")
        XCTAssertTrue(scrubber.exists)
        let band = 11 / max(scrubber.frame.height, 22)
        scrubber.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: band)).tap()
        let clock = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '00:2'")).firstMatch
        XCTAssertTrue(clock.waitForExistence(timeout: 3), "tapping at 80% should seek to about 0:24 of 0:30")
        snapshot("播放页")

        let playerToggle = element("player.toggle")
        playerToggle.tap()
        XCTAssertTrue(playerToggle.wait(for: \.label, toEqual: "播放", timeout: 5))

        element("player.queue").tap()
        XCTAssertTrue(element("queue").waitForExistence(timeout: 5))
        snapshot("播放列表")
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(element("player.close").waitForExistence(timeout: 5))
        element("player.close").tap()
        XCTAssertTrue(mini.waitForExistence(timeout: 5))
    }

    func testLaunchPerformance() {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
