/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2026 Lanka Software Foundation
 */

import { useNavigate } from "react-router-dom";
import { useAuth, useAutoSignin } from "react-oidc-context";
import { useCitizen } from "../auth";
import { Alert, AlertDescription, AlertTitle } from "../components/ui/alert";
import { Button } from "../components/ui/button";
import { Header } from "../components/header";
import { MultiStepForm } from "../components/multi-step-form";
import { PersonalInfoStep } from "../components/form-steps/personal-info-step";
import { ReviewDeclarationStep } from "../components/form-steps/review-declaration-step";

export default function Apply() {
  const navigate = useNavigate();
  const { isLoading, error, signinRedirect } = useAuth();
  const citizen = useCitizen();
  // Sends a visitor who isn't signed in to FUDI, which returns them here
  useAutoSignin();

  const handleSubmit = (data: Record<string, any>) => {
    // Store the application data for the success page
    const submissionData = {
      ...citizen,
      ...data["personal-info"],
      ...data["review-declaration"],
      submittedAt: new Date().toISOString(),
    };

    sessionStorage.setItem("submitted_application", JSON.stringify(submissionData));

    // Redirect to success page
    navigate("/success", { replace: true });
  };

  if (!citizen && error && !isLoading) {
    return (
      <div className="min-h-screen bg-background">
        <Header />
        <div className="max-w-md mx-auto px-4 py-16 space-y-4">
          <Alert variant="destructive">
            <AlertTitle>FUDI could not sign you in</AlertTitle>
            <AlertDescription>{error.message}</AlertDescription>
          </Alert>
          <Button onClick={() => signinRedirect()}>Try again</Button>
        </div>
      </div>
    );
  }

  if (!citizen) {
    return (
      <div className="min-h-screen bg-background flex items-center justify-center">
        <p>Loading...</p>
      </div>
    );
  }

  const steps = [
    {
      id: "personal-info",
      title: "Personal Information",
      description: "Enter your personal details",
      component: <PersonalInfoStep nic={citizen.nic} />,
    },
    {
      id: "review-declaration",
      title: "Review & Declaration",
      description: "Review your application and sign",
      component: <ReviewDeclarationStep />,
    },
  ];

  return (
    <div className="min-h-screen bg-background">
      <Header />
      <MultiStepForm steps={steps} onSubmit={handleSubmit} />
    </div>
  );
}
