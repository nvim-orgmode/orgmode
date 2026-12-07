local Capture = require('orgmode.capture')
local Templates = require('orgmode.capture.templates')
local Template = require('orgmode.capture.template')
local CaptureWindow = require('orgmode.capture.window')
local helpers = require('tests.plenary.helpers')
local org = require('orgmode')

describe('Menu Items', function()
  it('should create a menu item for each template', function()
    local templates = Templates:new({
      t = {
        description = 'todo',
      },
      b = {
        description = 'bookmark',
      },
      f = {
        description = 'file update',
      },
    })
    ---@diagnostic disable-next-line: invisible
    local menu_items = Capture:_create_menu_items(templates:get_list())
    assert.are.same(#menu_items, 3)
    assert.are.same(
      { 'b', 'f', 't' },
      vim.tbl_map(function(x)
        return x.key
      end, vim.fn.sort(menu_items))
    )
  end)

  it('should create one entry for multi-key shortcuts', function()
    local multikey_templates = Templates:new({
      k = 'Multikey templates',
      kt = {
        description = 'multikey todo',
      },
      kb = 'multikey bookmark',
      kbb = {
        description = 'browser bookmark',
      },
      kbf = {
        description = 'file bookmark',
      },
    })
    ---@diagnostic disable-next-line: invisible
    local menu_items = Capture:_create_menu_items(multikey_templates:get_list())
    assert.are.same(#menu_items, 1)
    assert.are.same(
      { 'k' },
      vim.tbl_map(function(x)
        return x.key
      end, vim.fn.sort(menu_items))
    )
  end)

  it('computes the sub templates', function()
    local multikey_templates = Templates:new({
      k = 'Multikey templates',
      kt = {
        description = 'multikey todo',
      },
      kb = 'multikey bookmark',
      kbb = {
        description = 'browser bookmark',
      },
      kbf = {
        description = 'file bookmark',
      },
    })
    ---@diagnostic disable-next-line: invisible
    local sub_template_items = Capture:_get_subtemplates('k', multikey_templates:get_list())
    local expected = Templates:new({
      b = 'multikey bookmark',
      bb = {
        description = 'browser bookmark',
      },
      bf = {
        description = 'file bookmark',
      },
      t = {
        description = 'multikey todo',
      },
    }):get_list()
    assert.are.same(expected, sub_template_items)
  end)

  it('should create one entry for multi-key shortcuts with subtemplates', function()
    local multikey_templates = Templates:new({
      k = {
        description = 'Multikey templates',
        subtemplates = {
          t = {
            description = 'multikey todo',
          },
          b = {
            description = 'multikey bookmark',
            subtemplates = {
              b = {
                description = 'browser bookmark',
              },
              f = {
                description = 'file bookmark',
              },
            },
          },
        },
      },
    })
    ---@diagnostic disable-next-line: invisible
    local menu_items = Capture:_create_menu_items(multikey_templates:get_list())
    assert.are.same(#menu_items, 1)
    assert.are.same(
      { 'k' },
      vim.tbl_map(function(x)
        return x.key
      end, vim.fn.sort(menu_items))
    )
  end)

  it('adds an ellipses', function()
    local templates = Templates:new({
      k = 'Multikey template',
    })
    ---@diagnostic disable-next-line: invisible
    local menu_item = Capture:_create_menu_items(templates:get_list())
    assert.are.same('Multikey template...', menu_item[1].label)
  end)
end)

describe('Refile', function()
  it('to empty file', function()
    local destination_file = helpers.create_file({})

    local capture_lines = {
      '* bar',
      '* foo',
      '* baz',
    }
    local capture_file = helpers.create_file(capture_lines)
    local source_headline = capture_file:get_headlines()[2]

    ---@diagnostic disable-next-line: invisible
    org.capture
      :_refile_from_org_file({
        source_headline = source_headline,
        destination_file = destination_file,
      })
      :wait()
    vim.cmd('edit ' .. vim.fn.fnameescape(destination_file.filename))
    assert.are.same({
      '* foo',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)

  it('to end', function()
    local destination_file = helpers.create_file({
      '* foobar',
      '        ',
      '',
      '\t\t\t\t',
      '',
    })

    local capture_lines = {
      '* foo',
      '** baz',
      '* bar',
    }
    local capture_file = helpers.create_file(capture_lines)
    assert(capture_file)
    local item = capture_file:get_headlines()[2]

    ---@diagnostic disable-next-line: invisible
    org.capture
      :_refile_from_org_file({
        destination_file = destination_file,
        source_headline = item,
      })
      :wait()
    vim.cmd('edit ' .. vim.fn.fnameescape(destination_file.filename))
    assert.are.same({
      '* foobar',
      '* baz',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)
  it('to headline', function()
    local destination_file = helpers.create_file({
      '* foobar',
      '        ',
      '',
      '\t\t\t\t',
      '',
      '* barbar',
      '',
      '        ',
      '',
    })

    local capture_lines = { '** baz' }
    local capture_file = helpers.create_file(capture_lines)
    local item = capture_file:get_headlines()[1]

    ---@diagnostic disable-next-line: invisible
    org.capture
      :_refile_from_org_file({
        destination_file = destination_file,
        source_headline = item,
        destination_headline = destination_file:get_headlines()[1],
      })
      :wait()
    vim.cmd('edit ' .. vim.fn.fnameescape(destination_file.filename))
    assert.are.same({
      '* foobar',
      '** baz',
      '* barbar',
      '',
      '        ',
      '',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)
  it('saves a refile under a headline in the same file', function()
    local file = helpers.create_file({ '* TODO Alpha', '* Target', '* TODO Gamma' })

    ---@diagnostic disable-next-line: invisible
    org.capture
      :_refile_from_org_file({
        source_headline = file:get_headlines()[1],
        destination_file = file,
        destination_headline = file:get_headlines()[2],
      })
      :wait()

    assert.are.same({ '* Target', '** TODO Alpha', '* TODO Gamma' }, vim.fn.readfile(file.filename))
    assert.is.False(vim.bo.modified)
  end)

  it('does not save a refile in the same file with unsaved edits', function()
    local file = helpers.create_file({ '* TODO Alpha', '* Target', '* TODO Gamma' })
    vim.api.nvim_buf_set_lines(0, -1, -1, false, { 'unsaved' })
    file = org.files:get(file.filename)

    ---@diagnostic disable-next-line: invisible
    org.capture
      :_refile_from_org_file({
        source_headline = file:get_headlines()[1],
        destination_file = file,
        destination_headline = file:get_headlines()[2],
      })
      :wait()

    assert.are.same({ '* TODO Alpha', '* Target', '* TODO Gamma' }, vim.fn.readfile(file.filename))
    assert.are.same(
      { '* Target', '** TODO Alpha', '* TODO Gamma', 'unsaved' },
      vim.api.nvim_buf_get_lines(0, 0, -1, false)
    )
  end)

  it('does not move subsequent sibling heading when promoting in same file', function()
    local file = helpers.create_file({
      '* Heading 1',
      '** Heading 2',
      '*** Heading 3',
      '*** Heading 4',
      '',
      '* Heading 5',
    })

    ---@diagnostic disable-next-line: invisible
    org.capture
      :_refile_from_org_file({
        source_headline = file:get_headlines()[3],
        destination_file = file,
        destination_headline = file:get_headlines()[5],
      })
      :wait()

    assert.are.same({
      '* Heading 1',
      '** Heading 2',
      '*** Heading 4',
      '',
      '* Heading 5',
      '** Heading 3',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)

  it('moves subtree without subsequent sibling heading when promoting in same file', function()
    local file = helpers.create_file({
      '* Heading 1',
      '** Heading 2',
      '*** Heading 3',
      '**** Child 3a',
      '*** Heading 4',
      '* Heading 5',
    })

    ---@diagnostic disable-next-line: invisible
    org.capture
      :_refile_from_org_file({
        source_headline = file:get_headlines()[3],
        destination_file = file,
        destination_headline = file:get_headlines()[6],
      })
      :wait()

    assert.are.same({
      '* Heading 1',
      '** Heading 2',
      '*** Heading 4',
      '* Heading 5',
      '** Heading 3',
      '*** Child 3a',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)

  it('does not move subsequent sibling when promoting to ancestor in same file', function()
    local file = helpers.create_file({
      '* Heading 1',
      '** Heading 2',
      '*** Heading 3',
      '*** Heading 4',
    })

    ---@diagnostic disable-next-line: invisible
    org.capture
      :_refile_from_org_file({
        source_headline = file:get_headlines()[3],
        destination_file = file,
        destination_headline = file:get_headlines()[1],
      })
      :wait()

    assert.are.same({
      '* Heading 1',
      '** Heading 2',
      '*** Heading 4',
      '** Heading 3',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)

  it('moves heading upward in the same file without moving subsequent sibling', function()
    local file = helpers.create_file({
      '* Target',
      '* Heading 1',
      '** Heading 2',
      '*** Heading 3',
      '*** Heading 4',
    })

    ---@diagnostic disable-next-line: invisible
    org.capture
      :_refile_from_org_file({
        source_headline = file:get_headlines()[4],
        destination_file = file,
        destination_headline = file:get_headlines()[1],
      })
      :wait()

    assert.are.same({
      '* Target',
      '** Heading 3',
      '* Heading 1',
      '** Heading 2',
      '*** Heading 4',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)
end)

describe('Capture', function()
  it('to empty file', function()
    local destination_file = helpers.create_file({})

    local capture_lines = { '* foo' }
    local capture_file = helpers.create_file(capture_lines)
    local item = capture_file:get_headlines()[1]
    local template = Template:new({
      properties = {
        empty_lines = {
          before = 2,
          after = 1,
        },
      },
    })
    local capture_window = CaptureWindow:new({ template = template })

    ---@diagnostic disable-next-line: invisible
    org.capture:_refile_from_capture_buffer({
      destination_file = destination_file,
      source_file = capture_file,
      source_headline = item,
      template = template,
      capture_window = capture_window,
    })
    vim.cmd('edit ' .. vim.fn.fnameescape(destination_file.filename))
    assert.are.same({
      '',
      '',
      '* foo',
      '',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)

  it('to end', function()
    local destination_file = helpers.create_file({
      '* foobar',
      '        ',
      '',
      '\t\t\t\t',
      '',
    })

    local capture_lines = { '** baz' }
    local capture_file = helpers.create_file(capture_lines)

    local template = Template:new({
      properties = {
        empty_lines = {
          before = 2,
          after = 1,
        },
      },
    })
    local capture_window = CaptureWindow:new({ template = template })
    assert(capture_file)
    local item = capture_file:get_headlines()[1]

    ---@diagnostic disable-next-line: invisible
    org.capture:_refile_from_capture_buffer({
      destination_file = destination_file,
      source_file = capture_file,
      source_headline = item,
      template = template,
      capture_window = capture_window,
    })
    vim.cmd('edit ' .. vim.fn.fnameescape(destination_file.filename))
    assert.are.same({
      '* foobar',
      '',
      '',
      '* baz',
      '',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)
  it('to beginning', function()
    local destination_file = helpers.create_file({
      '* foobar',
      '        ',
      '',
      '\t\t\t\t',
      '',
    })

    local capture_lines = { '** baz' }
    local capture_file = helpers.create_file(capture_lines)

    local template = Template:new({
      prepend = true,
      properties = {
        empty_lines = {
          before = 2,
          after = 1,
        },
      },
    })
    local capture_window = CaptureWindow:new({ template = template })
    assert(capture_file)
    local item = capture_file:get_headlines()[1]

    ---@diagnostic disable-next-line: invisible
    org.capture:_refile_from_capture_buffer({
      destination_file = destination_file,
      source_file = capture_file,
      source_headline = item,
      template = template,
      capture_window = capture_window,
    })
    vim.cmd('edit ' .. vim.fn.fnameescape(destination_file.filename))
    assert.are.same({
      '',
      '',
      '* baz',
      '',
      '* foobar',
      '        ',
      '',
      '\t\t\t\t',
      '',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)
  it('to headline', function()
    local destination_file = helpers.create_file({
      '* foobar',
      '        ',
      '',
      '\t\t\t\t',
      '',
      '* barbar',
      '',
      '        ',
      '',
    })

    local capture_lines = { '** baz' }
    local capture_file = helpers.create_file(capture_lines)
    local item = capture_file:get_headlines()[1]
    local template = Template:new({
      properties = {
        empty_lines = {
          before = 2,
          after = 1,
        },
      },
    })
    local capture_window = CaptureWindow:new({ template = template })

    ---@diagnostic disable-next-line: invisible
    org.capture:_refile_from_capture_buffer({
      destination_file = destination_file,
      source_file = capture_file,
      source_headline = item,
      destination_headline = destination_file:get_headlines()[1],
      template = template,
      capture_window = capture_window,
    })
    vim.cmd('edit ' .. vim.fn.fnameescape(destination_file.filename))
    assert.are.same({
      '* foobar',
      '',
      '',
      '** baz',
      '',
      '* barbar',
      '',
      '        ',
      '',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)

  it('to regex', function()
    local destination_file = helpers.create_file({
      '#+title foo',
      'appendhere',
      '',
      '* foobar',
      '* barbar',
    })

    local capture_lines = { '** baz' }
    local capture_file = helpers.create_file(capture_lines)
    local item = capture_file:get_headlines()[1]
    local template = Template:new({
      regexp = 'appendhere',
    })
    local capture_window = CaptureWindow:new({ template = template })

    ---@diagnostic disable-next-line: invisible
    org.capture:_refile_from_capture_buffer({
      destination_file = destination_file,
      source_file = capture_file,
      source_headline = item,
      template = template,
      capture_window = capture_window,
    })
    vim.cmd('edit ' .. vim.fn.fnameescape(destination_file.filename))
    assert.are.same({
      '#+title foo',
      'appendhere',
      '* baz',
      '',
      '* foobar',
      '* barbar',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)

  it('resolves function headline in template', function()
    local destination_file = helpers.create_file({
      '* dynamic title',
      '* barbar',
    })

    local capture_file = helpers.create_file({ '* baz' })
    local item = capture_file:get_headlines()[1]
    local template = Template:new({
      target = destination_file.filename,
      headline = function()
        return 'dynamic title'
      end,
    })
    local capture_window = CaptureWindow:new({ template = template })
    ---@diagnostic disable-next-line: invisible
    capture_window._bufnr = capture_file:bufnr()

    ---@diagnostic disable-next-line: invisible
    local opts = org.capture:_get_refile_vars(capture_window)
    assert.are.same(destination_file.filename, opts.destination_file.filename)
    assert.are.same('dynamic title', opts.destination_headline:get_title())

    ---@diagnostic disable-next-line: invisible
    org.capture:_refile_from_capture_buffer({
      destination_file = destination_file,
      source_file = capture_file,
      source_headline = item,
      destination_headline = opts.destination_headline,
      template = template,
      capture_window = capture_window,
    })
    vim.cmd('edit ' .. vim.fn.fnameescape(destination_file.filename))
    assert.are.same({
      '* dynamic title',
      '** baz',
      '* barbar',
    }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)
end)
