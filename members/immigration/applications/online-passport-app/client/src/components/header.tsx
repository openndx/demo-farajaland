/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2026 Lanka Software Foundation
 */

import {useCitizen} from "@/auth";
import {Button} from "@/components/ui/button";
import {Globe, LogOut, User, Search} from "lucide-react";
import {useAuth} from "react-oidc-context";
import {Link} from "react-router-dom";

export function Header() {
    const {signoutRedirect} = useAuth();
    const citizen = useCitizen();

    const signOut = () => {
        sessionStorage.removeItem("submitted_application");
        void signoutRedirect();
    };

    return (
        <header className="bg-white border-b border-border shadow-sm">
            <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
                <div className="flex items-center justify-between h-16">
                    {/* Logo and Title */}
                    <Link to="/">
                        <div className="flex items-center space-x-4">
                            <div className="flex-shrink-0">
                                <img src="/emblem.svg" alt="Farajaland emblem"
                                     className="h-10 w-10"/>
                            </div>
                            <div>
                                <h1 className="text-lg font-semibold text-foreground font-sans">Online Passport
                                    Application System</h1>
                                <p className="text-sm text-muted-foreground">Immigration Department</p>
                            </div>
                        </div>
                    </Link>

                    {/* Navigation and Language Options */}
                    <div className="flex items-center space-x-4">
                        <Button variant="ghost" size="sm" asChild>
                            <a href="/status" className="flex items-center">
                                <Search className="h-4 w-4 mr-2"/>
                                Track Status
                            </a>
                        </Button>

                        <Button variant="outline" size="sm" className="text-sm bg-transparent">
                            <Globe className="h-4 w-4 mr-2"/>
                            English
                        </Button>
                        {citizen ? (
                            <>
                                <span className="flex items-center text-sm">
                                    <User className="h-4 w-4 mr-2"/>
                                    {citizen.fullName}
                                </span>
                                <Button variant="ghost" size="sm" onClick={signOut}>
                                    <LogOut className="h-4 w-4 mr-2"/>
                                    Sign out
                                </Button>
                            </>
                        ) : (
                            <Button variant="ghost" size="sm" asChild>
                                {/* The form starts the sign-in. A full page load makes it try again after an error. */}
                                <a href="/apply" className="flex items-center">
                                    <User className="h-4 w-4 mr-2"/>
                                    Sign in
                                </a>
                            </Button>
                        )}
                    </div>
                </div>
            </div>
        </header>
    )
}
