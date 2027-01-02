/**
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (c) 2026 Lanka Software Foundation
 */

import { BrowserRouter as Router, Routes, Route } from 'react-router-dom';
import { Toaster } from './components/ui/toaster';
import Home from './pages/Home';
import Apply from './pages/Apply';
import Status from './pages/Status';
import Success from './pages/Success';
import PaymentGateway from './pages/PaymentGateway';

function App() {
  return (
    <Router>
      <Routes>
        <Route path="/" element={<Home />} />
        <Route path="/apply" element={<Apply />} />
        <Route path="/status" element={<Status />} />
        <Route path="/success" element={<Success />} />
        <Route path="/payment" element={<PaymentGateway />} />
      </Routes>
      <Toaster />
    </Router>
  );
}

export default App;
