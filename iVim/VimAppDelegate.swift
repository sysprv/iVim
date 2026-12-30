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
        gPIM.willEnterForeground()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        self.wasInBackground = true
        scenes_keeper_stash()
        gPIM.didEnterBackground()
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
    private func appendToEnvPath(_ path: String) {
        var old = String(cString: getenv("PATH"))
        old.append(":" + path)
        vim_setenv("PATH", old)
    }
    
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
        
        // setup python
        self.setupPython(withResourcePath: resPath)
        
        return true
    }
    
    private func setupPython(withResourcePath resPath: String) {
        numPythonInterpreters = 2
        let libPath = NSSearchPathForDirectoriesInDomains(.libraryDirectory,
                                                          .userDomainMask,
                                                          true)[0]
        let libHome = libPath + "/python"
        let pythonHome = resPath + "/python"
        let siteSubpath = "/lib/python3.7/site-packages"
        vim_setenv("PYTHONHOME", pythonHome)
        vim_setenv("PYTHONPATH", libHome + siteSubpath)
        let pipBin = pythonHome + siteSubpath + "/bin"
        let libBin = libHome + "/bin"
        self.appendToEnvPath(pipBin + ":" + libBin)
        vim_setenv("PYTHONIOENCODING", "utf-8")
        // setup pip: install into the writable one
        vim_setenv("PIP_PREFIX", libHome)
        vim_setenv("PIP_DISABLE_PIP_VERSION_CHECK", "yes")
//        vim_setenv("PIP_NO_COLOR", "yes")
    }
    
    private func setupShell(homePath: String, resPath: String) {
        vim_setenv("IVISH_CMD_DB", resPath + "/commandPersonalities.plist")
        // history file path
        vim_setenv("IVISH_HISTORY_FILE", homePath + "/.ivish_history")
    }
}
