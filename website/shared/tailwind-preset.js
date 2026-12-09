/** Shared Tailwind CSS preset consumed by website/admin/ */
export default {
  theme: {
    extend: {
      colors: {
        white: '#FFFFFF',
        navy: '#0F172A',
        cyan: {
          DEFAULT: '#06B6D4',
          ink: '#0E7490',
          soft: '#E6F8FB'
        },
        card: '#F1F1F2',
        selected: '#ECECEE',
        secondary: '#494F5D',
        border: {
          subtle: '#E2E3E5',
          control: '#6F747F'
        }
      },
      fontFamily: {
        sans: ['Roboto', 'Roboto Symbols', 'system-ui', '-apple-system', 'Segoe UI', 'sans-serif']
      },
      fontSize: {
        hero: ['48px', { lineHeight: '56px', fontWeight: '700', letterSpacing: '-0.02em' }],
        'hero-mobile': ['32px', { lineHeight: '40px', fontWeight: '700', letterSpacing: '-0.02em' }],
        title: ['36px', { lineHeight: '44px', fontWeight: '700', letterSpacing: '-0.015em' }],
        'title-mobile': ['28px', { lineHeight: '36px', fontWeight: '700', letterSpacing: '-0.015em' }],
        section: ['24px', { lineHeight: '32px', fontWeight: '600', letterSpacing: '-0.01em' }],
        subsection: ['18px', { lineHeight: '26px', fontWeight: '600' }],
        body: ['16px', { lineHeight: '24px', fontWeight: '400' }],
        meta: ['14px', { lineHeight: '20px', fontWeight: '400' }]
      },
      spacing: {
        1: '8px',
        2: '12px',
        3: '16px',
        4: '24px',
        5: '32px',
        6: '48px',
        7: '64px',
        8: '80px'
      },
      borderRadius: {
        control: '8px',
        card: '12px',
        dialog: '16px'
      },
      transitionDuration: {
        press: '100ms',
        update: '140ms',
        reveal: '160ms',
        confirm: '180ms',
        sheet: '220ms'
      },
      transitionTimingFunction: {
        enter: 'cubic-bezier(0.2, 0.8, 0.2, 1)',
        standard: 'cubic-bezier(0.4, 0, 0.2, 1)'
      },
      maxWidth: {
        container: '1200px',
        reading: '720px'
      }
    }
  }
};
