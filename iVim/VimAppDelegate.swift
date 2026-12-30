//
//  AppDelegate.swift
//  iVim
//
//  Created by Lars Kindler on 27/10/15.
//  Refactored by Terry
//  Copyright © 2015 Boogaloo. All rights reserved.
//

import UIKit
import ios_system

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {
    // set by SceneDelegate; gui_ios.m finds vim's view through it
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
//        self.logToFile()
        self.registerUserDefaultsValues()
        self.doPossibleCleaning()

        return true
    }
    
//    private func logToFile() {
//        let path = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true)[0]
//        let file = path + "/NSLog.log"
//        freopen(file, "a+", stderr)
//    }
    
    private func doPossibleCleaning() {
        DispatchQueue.main.async {
            scenes_keeper_clear_all()
        }
    }
    
    private func registerUserDefaultsValues() {
        register_auto_restore_enabled()
        VimViewController.registerExternalKeyboardUserDefaults()
    }
    
    @objc func VimStarter() {
        guard self.customizeEnv() else { return }
        var args = ["vim"]
        if !scenes_keeper_restore_prepare() {
            gSVO.showError("failed to auto-restore")
        } else if let spath = scene_keeper_valid_session_file_path() {
            let rCmd = "silent! source \(spath) | " +
            "silent! idocuments session"
            args += ["-c", rCmd]
        }
        args += LaunchArgumentsParser().parse()
        var argv = args.map { strdup($0) }
        VimMain(Int32(args.count), &argv)
        argv.forEach { free($0) }
    }
}

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var wasInBackground = false

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene,
            let app = UIApplication.shared.delegate as? AppDelegate else { return }
        let url = connectionOptions.urlContexts.first?.url
        if let window = app.window {
            // the system dropped the scene in the background and made a
            // new one; vim still runs and draws in the old window
            window.windowScene = windowScene
            self.window = window
            self.wasInBackground = true
            window.makeKeyAndVisible()
            url.map(self.open)
            return
        }

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIStoryboard(name: "Main", bundle: nil)
            .instantiateInitialViewController()
        self.window = window
        app.window = window
        window.makeKeyAndVisible()
//        Start Vim! (VimMain doesn't return)
        app.performSelector(
            onMainThread: #selector(AppDelegate.VimStarter),
            with: nil,
            waitUntilDone: false)
        if let url = url, !scene_keeper_add_pending_url_task({
            self.open(url)
        }) {
            self.open(url)
        }
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        URLContexts.forEach { self.open($0.url) }
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // unlike the application's callback, also called at launch
        guard self.wasInBackground else { return }
        self.wasInBackground = false
        self.vimView?.restoreBuffer()
        gPIM.willEnterForeground()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        self.wasInBackground = true
        scenes_keeper_stash()
        gPIM.didEnterBackground()
        self.reduceMemory()
    }

    private var vimView: VimView? {
        return (self.window?.rootViewController as? VimViewController)?.vimView
    }

    /// The less memory a suspended app uses, the longer iOS keeps it. Wait
    /// until iOS has taken its picture for the app switcher.
    private func reduceMemory() {
        let app = UIApplication.shared
        let task = app.beginBackgroundTask()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            guard self.wasInBackground else { return }
            self.vimView?.releaseBuffer()
        }
        // not on the main queue, which waits while vim is busy
        DispatchQueue.global().asyncAfter(deadline: .now() + 3) {
            app.endBackgroundTask(task)
        }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // resume focus
        gui_mch_flush()
    }

    private func open(_ url: URL) {
        _ = VimURLHandler(url: url)?.open()
    }
}

extension AppDelegate { // env setup
    private func customizeEnv() -> Bool {
        guard let resPath = Bundle.main.resourcePath else { return false }
        // for ios_system
        initializeEnvironment()
        // ios_system only reads extraCommandsDictionary.plist by itself
        // when side-loading; register iVim's commands (ivish, ctags)
        if let extra = Bundle.main.path(forResource: "extraCommandsDictionary",
                                        ofType: "plist"),
            let err = addCommandList(extra) {
            NSLog("failed to add extra commands: \(err)")
        }
        
        // setup vim
        let runtimePath = resPath + "/runtime"
        vim_setenv("VIM", resPath)
        vim_setenv("VIMRUNTIME", runtimePath)
        let docDir = NSSearchPathForDirectoriesInDomains(.documentDirectory,
                                                         .userDomainMask,
                                                         true)[0]
        vim_setenv("HOME", docDir)
        FileManager.default.changeCurrentDirectoryPath(docDir)
        
        // setup shell
        self.setupShell(homePath: docDir, resPath: resPath)
        self.setupPython(resPath: resPath)
        
        return true
    }
    
    // for :py3; the library is put in the app by the "Python library" phase
    private func setupPython(resPath: String) {
        vim_setenv("PYTHONHOME", resPath + "/python")
        // compiled modules: python can't write them next to the sources
        let caches = NSSearchPathForDirectoriesInDomains(.cachesDirectory,
                                                         .userDomainMask,
                                                         true)[0]
        vim_setenv("PYTHONPYCACHEPREFIX", caches + "/python")
    }
    
    private func setupShell(homePath: String, resPath: String) {
        vim_setenv("IVISH_CMD_DB", resPath + "/commandPersonalities.plist")
        // history file path
        vim_setenv("IVISH_HISTORY_FILE", homePath + "/.ivish_history")
    }
}
