import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { MemoryRouter, Route, Routes } from 'react-router-dom';
import { beforeEach, describe, expect, it } from 'vitest';
import { ToastProvider } from '../components/AdminUI';
import { setMockDelay } from '../data/mock';
import { resetMockStore } from '../data/mock/storage';
import { WA05ReleaseDetails } from '../screens/WA05ReleaseDetails';
import { WA06ReleaseInstaller } from '../screens/WA06ReleaseInstaller';
import { WA07ReleaseNotes } from '../screens/WA07ReleaseNotes';
import { WA08ReleaseReview } from '../screens/WA08ReleaseReview';

describe('Release Wizard (WA05-WA08)', () => {
  beforeEach(() => {
    setMockDelay(0);
    window.sessionStorage.clear();
    resetMockStore();
    window.history.replaceState({}, '', '/admin/releases/new/edit');
  });

  it('validates duplicate version and invalid semver in WA05', async () => {
    render(
      <MemoryRouter initialEntries={['/releases/new/edit']}>
        <Routes>
          <Route path="/releases/:id/edit" element={<WA05ReleaseDetails />} />
        </Routes>
      </MemoryRouter>
    );

    const versionInput = screen.getByLabelText('Version');
    fireEvent.change(versionInput, { target: { value: 'invalid' } });
    fireEvent.click(screen.getByRole('button', { name: /Save & Continue/i }));
    expect(await screen.findByRole('alert')).toHaveTextContent(/semantic format/i);

    // 1.0.6 already exists in SAMPLE_RELEASES
    fireEvent.change(versionInput, { target: { value: '1.0.6' } });
    fireEvent.click(screen.getByRole('button', { name: /Save & Continue/i }));
    expect(await screen.findByRole('alert')).toHaveTextContent(/already exists/i);
  });

  it('persists wizard draft data in sessionStorage across unmount/remount', async () => {
    const firstRender = render(
      <MemoryRouter initialEntries={['/releases/new/edit']}>
        <Routes>
          <Route path="/releases/:id/edit" element={<WA05ReleaseDetails />} />
        </Routes>
      </MemoryRouter>
    );

    fireEvent.change(screen.getByLabelText('Version'), { target: { value: '1.0.9' } });
    fireEvent.change(screen.getByLabelText('Release title'), { target: { value: 'Showroom Pulse v1.0.9 Beta' } });
    firstRender.unmount();

    render(
      <MemoryRouter initialEntries={['/releases/new/edit']}>
        <Routes>
          <Route path="/releases/:id/edit" element={<WA05ReleaseDetails />} />
        </Routes>
      </MemoryRouter>
    );

    expect((screen.getByLabelText('Version') as HTMLInputElement).value).toBe('1.0.9');
    expect((screen.getByLabelText('Release title') as HTMLInputElement).value).toBe('Showroom Pulse v1.0.9 Beta');
  });

  it('walks through Installer, Notes, and Publish confirmation sheet', async () => {
    render(
      <ToastProvider>
        <MemoryRouter initialEntries={['/releases/rel-107/edit']}>
          <Routes>
            <Route path="/releases/:id/edit" element={<WA05ReleaseDetails />} />
            <Route path="/releases/:id/installer" element={<WA06ReleaseInstaller />} />
            <Route path="/releases/:id/notes" element={<WA07ReleaseNotes />} />
            <Route path="/releases/:id/review" element={<WA08ReleaseReview />} />
            <Route path="/releases/:id" element={<div data-testid="published-detail">Release Detail</div>} />
          </Routes>
        </MemoryRouter>
      </ToastProvider>
    );

    await screen.findByDisplayValue('1.0.7');
    fireEvent.click(screen.getByRole('button', { name: /Save & Continue/i }));

    fireEvent.click(await screen.findByRole('button', { name: /Save & Continue to Notes/i }));

    fireEvent.click(await screen.findByRole('button', { name: /Continue to Review/i }));

    fireEvent.click(await screen.findByRole('button', { name: 'Publish release' }));

    expect(await screen.findByRole('dialog')).toBeInTheDocument();
    fireEvent.click(screen.getByRole('button', { name: 'Confirm publish' }));

    await waitFor(() => {
      expect(screen.getByTestId('published-detail')).toBeInTheDocument();
    });
  });

  it('shows conflict recovery banner when ?state=conflict is active on Publish', async () => {
    window.history.replaceState({}, '', '/admin/releases/rel-107/review?state=conflict');

    render(
      <ToastProvider>
        <MemoryRouter initialEntries={['/releases/rel-107/review']}>
          <Routes>
            <Route path="/releases/:id/review" element={<WA08ReleaseReview />} />
          </Routes>
        </MemoryRouter>
      </ToastProvider>
    );

    await screen.findByText(/Review & publish/i);
    fireEvent.click(screen.getByRole('button', { name: 'Publish release' }));
    fireEvent.click(await screen.findByRole('button', { name: 'Confirm publish' }));

    expect(await screen.findByRole('alert')).toHaveTextContent(/Someone published meanwhile, reload/i);
  });
});
